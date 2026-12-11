-- Cooldown Time in WoW Forever (LT-663): Rang-IDs eingebaut, Zauberbuch lernt Ränge beim Login, Rang 7 im Container-Filter
-- ohne gesehene Aura, Stapel-Schwelle der Leiste, "fehlt" im Kampf, Debug-Zeilen im Empfänger.
local alerts = cooldownTime.AuraAlerts
local state = wow.state

state.spellNames[324], state.spellNames[10432], state.spellNames[408510] =
  "Blitzschlagschild", "Blitzschlagschild", "Wasserschild"
state.spellNames[8017], state.spellNames[10399] = "Felsbeißer", "Felsbeißer"
state.spellNames[408505] = "Waffe des Mahlstroms"
state.knownSpells = { [10432] = true }
state.spellBook = { { 324, true }, { 10432 }, { 10399 } }

local debugLines = {}
cooldownTime.SetDebugRecorder(function(area, text) debugLines[#debugLines + 1] = area .. " " .. text end)

wow.login({ class = "SHAMAN" })
wow.advance(1)
wow.update(1)

local function group(id)
  for _, container in ipairs(state.auraContainers or {}) do
    if container._groups[id] then return container._groups[id] end
  end
end
local function rule(id)
  for _, entry in ipairs(alerts.State().rules) do
    if entry.id == id then return entry end
  end
end
local function tick() wow.advance(1) wow.update(1) end

-- eingebaut: alle Blitzschlagschild-Ränge und Wasserschild; die auf Forever fehlenden IDs nicht mehr
local shield = group("shamanShield").options.candidateFilters.includeSpellIDs
for _, id in ipairs({ 324, 325, 905, 945, 8134, 10431, 10432, 408510 }) do expectTrue("Filter Schild " .. id, shield[id]) end
expect("24398 nicht mehr", shield[24398], nil)
expect("52127 nicht mehr", shield[52127], nil)

-- Zauberbuch: nur Ränge, deren Name zu einer Regel passt, und nur ohne eingebaute ID
expect("kein Lernen eingebauter IDs", cooldownTime.db.learned.shamanShield, nil)
state.spellNames[99001] = "Blitzschlagschild"
state.spellBook[#state.spellBook + 1] = { 99001 }
wow.fire("SPELLS_CHANGED")
expectTrue("neuer Rang aus dem Zauberbuch gelernt", cooldownTime.db.learned.shamanShield[99001])
expect("fremde Zauber nicht gelernt", cooldownTime.db.learned.maelstrom, nil)
tick()
expectTrue("Filter zieht nach", group("shamanShield").options.candidateFilters.includeSpellIDs[99001])

-- Stapel-Leiste ab Schwelle 5; "fehlt" zeigt im Kampf das Warn-Symbol; Zustandswechsel stehen im Debug-Log
expect("Leiste ab 5", group("maelstrom").button._applicationBarOptions.minApplications, 5)
state.buffs = {}
tick()
expect("fehlt ohne Sperre: aktiv", rule("shamanShield").active, true)
state.combatLockdown, state.aurasSecret = true, true
wow.fire("PLAYER_REGEN_DISABLED")
tick()
expectTrue("Container-Modus im Kampf", alerts.State().containerMode)
expectTrue("fehlt im Kampf: Warn-Symbol", rule("shamanShield").viewIconShown)
local trace = alerts.Trace()
expectTrue("Verlauf hat Wechsel", #trace.transitions >= 2)
local shieldTrace
for _, r in ipairs(trace.rules) do
  if r.id == "shamanShield" then shieldTrace = r end
end
expectTrue("Verlauf: IDs und gelernte", #shieldTrace.ids >= 9 and shieldTrace.learned[1] == 99001)
local sawActive, sawMode
for _, line in ipairs(debugLines) do
  if line:find("auraAlerts shamanShield: active", 1, true) then sawActive = true end
  if line:find("container mode true", 1, true) then sawMode = true end
end
expectTrue("Debug: active-Wechsel", sawActive)
expectTrue("Debug: Container-Modus", sawMode)
expect("keine Lua-Fehler", #wow.errors, 0)
