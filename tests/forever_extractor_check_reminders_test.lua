-- LT-290/LT-808: Prüfungen mit Situation laufen beim Auslöser von selbst und schreiben ins Debug-Log (Zeile mit trigger);
-- je Prüfung höchstens alle 300 s; ohne Fenster, ohne Bestätigung.
local extractor = wow.loadExtractor()
wow.login()
local Reminders = extractor.CheckReminders
expectTrue("Erinnerung geladen", Reminders ~= nil)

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

expect("ohne Auslöser kein Lauf", autoLines("LT273.questmarks.instance", "instance"), 0)

-- Instanz betreten: Prüfung der Situation läuft sofort
wow.state.instance = { type = "party", name = "Test" }
wow.fire("PLAYER_ENTERING_WORLD")
settle()
expect("Instanz-Prüfung lief", autoLines("LT273.questmarks.instance", "instance"), 1)
expect("kein Fenster mehr", _G.LevelTimerCheckReminder, nil)

-- Gleich nochmal: gesperrt bis MIN_SECONDS vorbei
wow.fire("PLAYER_ENTERING_WORLD")
settle()
expect("nicht doppelt", autoLines("LT273.questmarks.instance", "instance"), 1)
wow.advance(301)
wow.fire("PLAYER_ENTERING_WORLD")
settle()
expect("nach 5 min wieder", autoLines("LT273.questmarks.instance", "instance"), 2)

-- Bosskill zählt erst nach dem Kampf
wow.state.combatLockdown = true
wow.fire("ENCOUNTER_END", 1, "Boss", 1, 5, 1)
settle()
expect("vor Kampfende nichts", autoLines("LT321.bossKills.sources", "bossKill"), 0)
wow.state.combatLockdown = false
wow.fire("PLAYER_REGEN_ENABLED")
settle()
expect("Bosskill nach Kampf", autoLines("LT321.bossKills.sources", "bossKill"), 1)
expect("Kampf in Instanz", autoLines("LT279.kills.events", "afterCombat"), 1)

-- Nur-Instanz-Prüfung läuft draußen nicht
wow.state.instance = nil
wow.advance(301)
wow.fire("PLAYER_REGEN_ENABLED")
settle()
expect("draußen keine Instanz-Prüfung", autoLines("LT279.kills.events", "afterCombat"), 1)
expect("draußen allgemeine Prüfung", autoLines("LT267.combatlog.api", "afterCombat"), 2)
expect("keine Lua-Fehler", #wow.errors, 0)
