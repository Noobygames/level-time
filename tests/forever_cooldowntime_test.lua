-- Cooldown Time (neben Level Time) in WoW Forever: Aura-Regeln ohne Sperre (fehlt, Stapel 4 gegen 5, aktiv), gelernte
-- Rang-IDs, Aura-Container nur ohne Sperre mit Filter und Stapel-Leiste, Umschalten mit der Sperre, Kampftöne.
local alerts = cooldownTime.AuraAlerts
local state = wow.state

state.spellNames[324], state.spellNames[408510] = "Blitzschlagschild", "Wasserschild"
state.spellNames[99001] = "Blitzschlagschild"
state.spellNames[408505], state.spellNames[16246] = "Waffe des Mahlstroms", "Freizaubern"
state.knownSpells = { [324] = true }

local function tick()
  wow.advance(1)
  wow.update(1)
end

local function rule(id)
  for _, entry in ipairs(alerts.State().rules) do
    if entry.id == id then return entry end
  end
end

-- Gruppe einer Regel im Aura-Container (Level Time baut daneben einen eigenen Container)
local function group(id)
  for _, container in ipairs(wow.state.auraContainers or {}) do
    if container._groups[id] then return container._groups[id] end
  end
end

-- Gebaut wird nur ohne Kampfsperre: im Login mit Sperre entsteht kein Container
state.combatLockdown = true
wow.login({ class = "SHAMAN" })
-- ruhige Voreinstellung: nur Mahlstrom und Freizaubern leuchten, nur Mahlstrom spielt einen Ton
local function ruleDef(id)
  for _, definition in ipairs(cooldownTime.AuraRules.ForPlayer()) do
    if definition.id == id then return definition end
  end
end
local Rules = cooldownTime.AuraRules
expect("Standard: Schild ohne Ton", Rules.SoundOn(ruleDef("shamanShield")), false)
expect("Standard: Schild ohne Rand", Rules.EdgeOn(ruleDef("shamanShield")), false)
expect("Standard: Freizaubern ohne Ton", Rules.SoundOn(ruleDef("clearcasting")), false)
expect("Standard: Freizaubern leuchtet", Rules.GlowOn(ruleDef("clearcasting")), true)
expect("Standard: Mahlstrom mit Ton und Leuchten", Rules.SoundOn(ruleDef("maelstrom")) and Rules.GlowOn(ruleDef("maelstrom")), true)
expect("Standard: Elementarbeherrschung ohne Leuchten", Rules.GlowOn(ruleDef("elementalMastery")), false)
-- die Abläufe unten prüfen Ton und Rand: hier eingeschaltet
cooldownTime.db.noSound.shamanShield, cooldownTime.db.noSound.clearcasting = nil, nil
cooldownTime.db.ruleCfg.shamanShield = { glow = "edge" }
cooldownTime.ApplySettings()
tick()
expect("acht Regeln für Schamanen", #alerts.State().rules, 8)
expectTrue("mit Sperre kein Container der Regeln", group("shamanShield") == nil)
state.combatLockdown = false
tick()
expectTrue("ohne Sperre je Regel ein Container", group("shamanShield") and group("maelstrom") and group("clearcasting"))
local containerCount
expect("Level Time daneben geladen", LevelTimerAPI ~= nil, true)

-- fehlt: ohne Schild warnt die Regel, mit Schild nicht
expect("Schild fehlt: aktiv", rule("shamanShield").active, true)
expectTrue("Warn-Symbol sichtbar", rule("shamanShield").viewIconShown)
expectTrue("Rand sichtbar", rule("shamanShield").viewEdgeShown)
expect("Freizaubern fehlt: nicht aktiv", rule("clearcasting").active, false)
state.buffs = { { name = "Wasserschild", spellId = 408510, icon = 132315, applications = 3 } }
tick()
expect("Schild da: nicht aktiv", rule("shamanShield").active, false)
expectTrue("Warn-Symbol aus", not rule("shamanShield").viewIconShown)

-- fremder Rang gleichen Namens: zählt und wird gelernt, der Filter des Containers zieht ohne Sperre nach
state.buffs = { { name = "Blitzschlagschild", spellId = 99001, icon = 136048, applications = 1 } }
tick()
expect("Rang erkannt", rule("shamanShield").active, false)
expect("Rang gelernt", rule("shamanShield").learned, 1)
expectTrue("gelernt in den Einstellungen", cooldownTime.db.learned.shamanShield[99001])
tick()
local shieldFilter = group("shamanShield").options.candidateFilters.includeSpellIDs
expectTrue("Filter mit gelernter ID", shieldFilter[99001] and shieldFilter[408510] and not shieldFilter[974])

-- Stapel: 4 nicht, 5 ja; Ton ohne Sperre beim Wechsel
state.buffs = { { name = "Waffe des Mahlstroms", spellId = 408505, icon = 1, applications = 4 },
  { name = "Wasserschild", spellId = 408510, icon = 2, applications = 1 } }
tick()
expect("4 Stapel: nicht aktiv", rule("maelstrom").active, false)
local before = #state.soundFiles
state.buffs[1].applications = 5
tick()
expect("5 Stapel: aktiv", rule("maelstrom").active, true)
expectTrue("5 Stapel: Symbol und Rand", rule("maelstrom").viewIconShown and rule("maelstrom").viewEdgeShown)
expect("Ton beim Wechsel", #state.soundFiles, before + 1)
tick()
expect("Ton nur einmal", #state.soundFiles, before + 1)

-- aktiv: Freizaubern erkannt über ID
state.buffs[3] = { name = "Freizaubern", spellId = 16246, icon = 3, applications = 1 }
tick()
expect("Freizaubern aktiv", rule("clearcasting").active, true)

-- Container: Filter, Stapel-Leiste mit Schwelle 5, Symbol, Töne
local byGroup = { maelstrom = group("maelstrom"), clearcasting = group("clearcasting"), shamanShield = group("shamanShield") }
expectTrue("Filter Mahlstrom", byGroup.maelstrom.options.candidateFilters.includeSpellIDs[408505])
expectTrue("Filter Freizaubern", byGroup.clearcasting.options.candidateFilters.includeSpellIDs[16246])
expect("Stapel min", byGroup.maelstrom.button._applicationBarOptions.minApplications, 5)
expect("Stapel max", byGroup.maelstrom.button._applicationBarOptions.maxApplications, 5)
expect("Leiste ist StatusBar", byGroup.maelstrom.button._applicationBar._type, "StatusBar")
expectTrue("Symbol gebunden", byGroup.clearcasting.button._icon ~= nil and byGroup.shamanShield.button._icon ~= nil)
expect("ein Knopf je Regel", byGroup.maelstrom.options.maxFrameCount, 1)
local added, removed, other = 0, 0, 0
for _, sound in pairs(state.auraSounds) do
  if sound.trigger == Enum.UnitAuraSoundTrigger.Added then added = added + 1
  elseif sound.trigger == Enum.UnitAuraSoundTrigger.Removed then removed = removed + 1 else other = other + 1 end
end
expect("Ton beim Hinzukommen: Freizaubern (3 IDs)", added, 3)
expect("Ton beim Entfernen: Schild (4 IDs plus gelernte, nicht Erdschild)", removed >= 4, true)
for _, sound in pairs(state.auraSounds) do expectTrue("kein Ton für Erdschild", sound.info.spellID ~= 974) end
expect("kein Kampfton für Stapel", other, 0)

-- Kampfton nur ohne Bremse: Restzeit-Schwelle und Anzeigebedingung lassen den Lua-Weg spielen (sonst Ton ohne Alarm)
local clearcasting = cooldownTime.AuraRules.FindForPlayer("clearcasting")
expectTrue("Kampfton Freizaubern vorhanden", rule("clearcasting").sounds > 0)
cooldownTime.RuleConfig.Set(clearcasting, "remaining", 5)
tick()
expect("Restzeit-Schwelle: kein Kampfton", rule("clearcasting").sounds, 0)
cooldownTime.RuleConfig.Set(clearcasting, "remaining", 0)
cooldownTime.Conditions.Set("alert:clearcasting", "combat", true)
tick()
expect("Anzeigebedingung: kein Kampfton", rule("clearcasting").sounds, 0)
cooldownTime.Conditions.Set("alert:clearcasting", "combat", false)
tick()
expectTrue("ohne Bremse wieder Kampfton", rule("clearcasting").sounds > 0)

-- Sperre: Blizzard zeigt, Lua friert ein, nichts wird neu gebaut
local soundsBefore = #state.soundFiles
containerCount = #state.auraContainers  -- Aura-Leiste baut ihren Container beim ersten Ereignis ohne Sperre
state.aurasSecret = true
state.combatLockdown = true
state.buffs = {}
tick()
local locked = alerts.State()
expectTrue("Container-Modus", locked.containerMode)
-- Regeln mit bekanntem Zauber (die anderen sind nicht verfügbar: kein Halter); "fehlt" zeigt im Kampf keinen Knopf
local WITH_HOLDER = { clearcasting = true, shamanShield = true, maelstrom = true }
for _, entry in ipairs(locked.rules) do
  if entry.id == "shamanShield" then
    expectTrue("fehlt: kein Blizzard-Knopf im Kampf", not entry.holderShown)
  else
    expectTrue("Kampf-Wirkungen an " .. entry.id, entry.holderShown or not WITH_HOLDER[entry.id])
  end
end
-- Blizzard zeigt den Knopf bei vorhandener Aura: die Wirkungen darunter sind dann sichtbar (nie von uns geschaltet)
local button = group("clearcasting").button
rawset(button, "_shown", true)
expectTrue("Kampf: Wirkungen sichtbar, wenn Blizzard den Knopf zeigt", rule("clearcasting").kitIconVisible)
expectTrue("Kampf: Rand sichtbar", rule("clearcasting").kitEdgeVisible)
alerts.Refresh()  -- Einstellungen im Kampf: nichts am Knopf anfassen
tick()
expect("Kampf: kein Aufruf in den gesperrten Knopf", state.auraButtonDenied, nil)
expect("Lua eingefroren: Freizaubern", rule("clearcasting").active, true)
expectTrue("gesperrt: Symbol doppelt vermieden", not rule("clearcasting").viewIconShown)
expectTrue("fehlt: Stand vom Kampfbeginn (Schild war da), keine Warnung", not rule("shamanShield").viewIconShown)
expect("kein Ton der Lua-Seite im Kampf", #state.soundFiles, soundsBefore)
expect("kein neuer Container im Kampf", #state.auraContainers, containerCount)

-- Sperre vorbei: Lua wertet wieder aus, Container-Wirkungen aus
state.aurasSecret = false
state.combatLockdown = false
tick()
local free = alerts.State()
expectTrue("Container-Modus aus", not free.containerMode)
for _, entry in ipairs(free.rules) do
  expectTrue("Kampf-Wirkungen aus " .. entry.id, not entry.holderShown)
  -- Halter nur durchsichtig, nie versteckt: Blizzards Container hört UNIT_AURA nur, solange er sichtbar ist
  expectTrue("Halter bleibt gezeigt " .. entry.id, entry.holderFrameShown or not WITH_HOLDER[entry.id])
end
expect("ohne Buffs: Freizaubern aus", rule("clearcasting").active, false)
expect("ohne Buffs: Schild fehlt", rule("shamanShield").active, true)
expect("kein Ton nach dem Kampf", #state.soundFiles, soundsBefore)

-- fehlt nur mit bekanntem Zauber und lebend (ohne Sperre und mit Sperre)
state.knownSpells = {}
tick()
expect("Zauber unbekannt: keine Warnung", rule("shamanShield").active, false)
state.knownSpells = { [324] = true }
state.dead = true
tick()
expect("tot: keine Warnung", rule("shamanShield").active, false)
state.dead = false
state.knownSpells = {}
state.aurasSecret, state.combatLockdown = true, true
tick()
expectTrue("Kampf, Zauber unbekannt: keine Warnung unter dem Abdeck-Knopf", not rule("shamanShield").viewIconShown)
state.aurasSecret, state.combatLockdown = false, false
state.knownSpells = { [324] = true }
tick()
expect("bekannt und lebend: Warnung", rule("shamanShield").active, true)

-- Schild fehlt beim Kampfbeginn: Warnung bleibt im Kampf, eigenes Neuzaubern nimmt sie weg
state.aurasSecret, state.combatLockdown = true, true
tick()
expectTrue("Kampf: fehlender Schild bleibt gewarnt", rule("shamanShield").viewIconShown)
wow.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-1", 974)
expectTrue("fremder Zauber: Warnung bleibt", rule("shamanShield").viewIconShown)
wow.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-2", 324)
expectTrue("Neuzaubern im Kampf: Warnung weg", not rule("shamanShield").viewIconShown)
expect("Neuzaubern im Kampf: nicht aktiv", rule("shamanShield").active, false)
state.aurasSecret, state.combatLockdown = false, false
tick()
expect("nach dem Kampf wieder gelesen", rule("shamanShield").active, true)

-- abgeschaltete Regel: keine Kampfwarnung, keine Kampftöne; wieder an: Töne zurück
local function removedSounds()
  local count = 0
  for _, sound in pairs(state.auraSounds) do
    if sound.trigger == Enum.UnitAuraSoundTrigger.Removed then count = count + 1 end
  end
  return count
end
local withSounds = removedSounds()
expectTrue("Schildtöne vorhanden", withSounds >= 4)
cooldownTime.db.disabled.shamanShield = true
tick()
expect("Regel aus: Kampftöne entfernt", removedSounds(), 0)
state.aurasSecret, state.combatLockdown = true, true
tick()
expectTrue("Regel aus: keine Kampfwarnung", not rule("shamanShield").viewIconShown)
state.aurasSecret, state.combatLockdown = false, false
cooldownTime.db.disabled.shamanShield = nil
tick()
expect("Regel wieder an: Kampftöne zurück", removedSounds(), withSounds)

-- Namen ohne Treffer werden nicht bei jedem Aufruf neu aufgelöst
local lookups, getName = 0, C_Spell.GetSpellName
C_Spell.GetSpellName = function(id) lookups = lookups + 1; return getName(id) end
local unnamed = { id = "unnamed", spellIDs = { 999991, 999992 } }
cooldownTime.AuraRules.Ids(unnamed)
local afterFirst = lookups
cooldownTime.AuraRules.Ids(unnamed)
C_Spell.GetSpellName = getName
expect("Namensauflösung gecacht", lookups, afterFirst)

-- Vorschau (/ct): alle Wirkungen für fünf Sekunden
alerts.TogglePreview()
expectTrue("Vorschau: Freizaubern", rule("clearcasting").viewIconShown and rule("clearcasting").viewEdgeShown)
expectTrue("Vorschau: Mahlstrom", rule("maelstrom").viewIconShown)
alerts.TogglePreview()
expectTrue("Vorschau aus", not rule("maelstrom").viewIconShown)
expect("keine Fehler", #wow.errors, 0)
