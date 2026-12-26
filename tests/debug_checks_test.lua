-- /lt debug check in Retail: jede Prüfung aus DebugChecks.lua läuft ohne Lua-Fehler und schreibt ein Ergebnis;
-- Ereignis-Proben für Taint und Chatzeilen (ns.Print) landen im laufenden Log. Gleiche Prüfung für Classic Era
-- (era_debug_checks) und WoW Forever (forever_debug_checks).
local Checks = dofile(ADDON_DIR .. "/tests/debug_check_helper.lua")
local hasLine = Checks.Line

wow.login()
Checks.Run(Checks.ALL_CLIENTS)
Checks.CheckLiveLog()

-- LT-517: Reihenfolge von XP-Update und Level-Up als eigene Probe (beim Level-Up und beim ersten XP-Update danach)
wow.fire("PLAYER_XP_UPDATE", "player")
wow.fire("PLAYER_LEVEL_UP", 11)
expectTrue("Level-Up-Probe", hasLine('"event":"LT517.xp.levelup_order"') ~= nil and hasLine('"phase":"levelUp"') ~= nil
  and hasLine('"secondsBefore":0') ~= nil)
expect("XP-Update danach noch offen", hasLine('"phase":"xpUpdateAfter"'), nil)
wow.advance(1)
wow.fire("PLAYER_XP_UPDATE", "player")
expectTrue("XP-Update nach dem Level-Up", hasLine('"phase":"xpUpdateAfter"') ~= nil and hasLine('"secondsAfter":1') ~= nil)
-- LT-474: XP sinkt ohne Level-Up -> nach dem Zeitfenster als Rückgang gemeldet; mit Level-Up danach nicht
wow.advance(10)
local xpBefore = wow.state.xp
wow.state.xp = 500
wow.fire("PLAYER_XP_UPDATE", "player")
wow.state.xp = 100
wow.fire("PLAYER_XP_UPDATE", "player")
expect("XP-Rückgang noch im Zeitfenster", hasLine('"event":"LT474.xp.drop_without_levelup"'), nil)
wow.advance(6)
wow.fire("PLAYER_XP_UPDATE", "player")
expectTrue("XP-Rückgang ohne Level-Up gemeldet", hasLine('"event":"LT474.xp.drop_without_levelup"') ~= nil)
wow.state.xp = xpBefore
expect("keine Lua-Fehler im Log-Betrieb", #wow.errors, 0)

-- Entscheidungen der Module als Debug-Zeilen: im Kampf zurückgehaltene Einblendung
wow.state.inCombat = true
addon.Alerts.Show("Kampftest", addon.Alerts.WARNING_COLOR, { combat = "hold" })
expectTrue("Einblendung zurückgehalten", hasLine('"msg":"in combat: hold"') ~= nil)
wow.state.inCombat = false
wow.fire("PLAYER_REGEN_ENABLED")
expectTrue("nach dem Kampf gezeigt", hasLine("combat over, showing 1 held") ~= nil and hasLine("shown Kampftest") ~= nil)
expect("keine Lua-Fehler am Ende", #wow.errors, 0)
