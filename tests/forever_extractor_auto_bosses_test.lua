-- LT-290: Boss- und Beute-Prüfungen laufen von selbst (Trigger instanceLoot, bossTargeted, instance, bossKill)
local extractor = wow.loadExtractor()
wow.login()
expectTrue("Auto-Bosse geladen", extractor.CheckReminders ~= nil)

local function autoLines(name, trigger)
  local found = 0
  for _, line in ipairs(addon.DebugLog.Lines()) do
    if line:find('"name":"' .. name .. '"', 1, true) and line:find('"trigger":"' .. trigger .. '"', 1, true) then
      found = found + 1
    end
  end
  return found
end
local function settle() for _ = 1, 20 do wow.runTimers() end end

-- draußen: nichts
wow.fire("LOOT_CLOSED")
settle()
expect("draußen keine Beute-Prüfung", autoLines("LT740.reals.reset", "instanceLoot"), 0)

wow.state.instance = { type = "party", name = "Test" }
wow.fire("PLAYER_ENTERING_WORLD")
settle()
expect("Instanz-Prüfung", autoLines("LT200.instance.master", "instance"), 1)

wow.fire("LOOT_CLOSED")
settle()
expect("Beute: Währung", autoLines("LT740.reals.currency", "instanceLoot"), 1)
expect("Beute: Reset", autoLines("LT740.reals.reset", "instanceLoot"), 1)

-- Boss im Ziel, außer Kampf
wow.state.units.target = { name = "Boss", classification = "normal" }
wow.fire("PLAYER_TARGET_CHANGED")
settle()
expect("Trashmob kein Auslöser", autoLines("LT708.raid.restrictions", "bossTargeted"), 0)
wow.state.units.target = { name = "Boss", classification = "elite", level = -1 }
wow.fire("PLAYER_TARGET_CHANGED")
settle()
expect("Boss: Einschränkungen", autoLines("LT708.raid.restrictions", "bossTargeted"), 1)
expect("Boss: Zauberherkunft", autoLines("LT708.raid.castIdentity", "bossTargeted"), 1)

-- Weltboss-Klassifizierung (nach 5 min wieder erlaubt)
wow.advance(301)
wow.state.units.target = { name = "Boss", classification = "worldboss" }
wow.fire("PLAYER_TARGET_CHANGED")
settle()
expect("Weltboss", autoLines("LT708.raid.restrictions", "bossTargeted"), 2)

-- Bosskill nach dem Kampf
wow.advance(301)
wow.fire("ENCOUNTER_END", 1, "Boss", 1, 5, 1)
wow.fire("PLAYER_REGEN_ENABLED")
settle()
expect("Lauf nach Bosskill", autoLines("LT226.runs.live", "bossKill"), 1)
-- LT-810: jeder Bosskill (minSeconds = 0), damit der Endstand des Laufs im Log steht
wow.advance(60)
wow.fire("ENCOUNTER_END", 2, "Boss", 1, 5, 1)
wow.fire("PLAYER_REGEN_ENABLED")
settle()
expect("zweiter Bosskill kurz danach", autoLines("LT226.runs.live", "bossKill"), 2)
expect("keine Lua-Fehler", #wow.errors, 0)
