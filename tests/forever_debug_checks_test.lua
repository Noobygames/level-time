-- /lt debug check in WoW Forever (Interface 16001): wie debug_checks, alle Prüfungen ohne Lua-Fehler mit Ergebnis.
local Checks = dofile(ADDON_DIR .. "/tests/debug_check_helper.lua")
local hasLine = Checks.Line

wow.login()
wow.state.lfgResults = { [7] = { { name = "Thrall", level = 20, areaName = "Durotar", classFilename = "SHAMAN" } } }
Checks.Run({ "430.sleep.state", unpack(Checks.ALL_CLIENTS) })
Checks.CheckLiveLog()

-- Gruppensuche (LT-72): Suchergebnis und Überfahren schreiben die Felder nebenbei mit
wow.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
expectTrue("Suchergebnis-Probe", hasLine('"event":"lfg.results"') ~= nil)
LFGBrowseSearchEntryTooltip_UpdateAndShow(LFGBrowseSearchEntryTooltip, 7)
expectTrue("Überfahren-Probe", hasLine('"event":"lfg.hover"') ~= nil and hasLine('"variant":"classic"') ~= nil)
expect("keine Lua-Fehler bei der Gruppensuche", #wow.errors, 0)

-- Ohne Kampflog-Abruf (Forever) meldet niemand COMBAT_LOG_EVENT_UNFILTERED an: das Anmelden ist dort verboten
-- (ADDON_ACTION_FORBIDDEN, LT-316)
expect("kein Kampflog-Event angemeldet", wow.findFrame(function(frame)
  return frame._events.COMBAT_LOG_EVENT_UNFILTERED ~= nil
end), nil)

-- LT-408: /lt debug lfgsearch sucht zweimal aus dem Befehl und einmal aus dem Timer, je mit einer Sprache
wow.state.lfgWindow = { categories = { [2] = "Dungeons" }, activities = { [2] = { 900 } }, filtered = {} }
wow.state.lfgLanguages = { filter = { enUS = true }, available = { "enUS", "deDE" }, defaults = { enUS = true } }
wow.lfgCalls = {}
SlashCmdList.LEVELTIMER("debug lfgsearch")
expect("Probe: zwei Suchen sofort", #wow.lfgCalls, 2)
expect("Probe: zweite Sprache", next(wow.lfgCalls[2][5]), "deDE")
wow.advance(3)
wow.runTimers()
expect("Probe: dritte Suche aus dem Timer", #wow.lfgCalls, 3)
expectTrue("Probe im Log", hasLine('"area":"lfg.searchProbe"') ~= nil)
expect("Probe ohne Fehler", #wow.errors, 0)

-- LT-553: geöffneter Lehrer schreibt Art und Zeilen roh mit (Waffenmeister von Klassenlehrern unterscheiden)
wow.state.trainer.services = { { name = "Stangenwaffen", serviceType = "available", texture = "x", reqLevel = 20, subText = "" } }
wow.fire("TRAINER_SHOW")
local trainerLine = hasLine('"event":"LT553.trainer.kind"')
expectTrue("Lehrer-Probe im Log", trainerLine ~= nil and trainerLine:find("Stangenwaffen", 1, true) ~= nil
  and trainerLine:find('"trainerType":"0"', 1, true) ~= nil)
wow.state.trainer.services = {}
expect("Lehrer-Probe ohne Fehler", #wow.errors, 0)

-- LT-556: schrumpft die Gruppe, stehen die Systemmeldungen davor und danach im Log
wow.state.groupSize = 5
wow.fire("GROUP_ROSTER_UPDATE")
wow.fire("CHAT_MSG_SYSTEM", "Thrall wurde aus der Gruppe entfernt.")
wow.state.groupSize = 4
wow.fire("GROUP_ROSTER_UPDATE")
wow.fire("CHAT_MSG_SYSTEM", "Nachricht danach")
local shrinkLine = hasLine('"event":"LT556.lfg.memberRemoved"')
expectTrue("Gruppen-Probe: Meldung davor", shrinkLine ~= nil and shrinkLine:find('"from":5', 1, true) ~= nil
  and shrinkLine:find("Thrall wurde aus der Gruppe entfernt.", 1, true) ~= nil)
expectTrue("Gruppen-Probe: Meldung danach", hasLine('"after":"Nachricht danach"') ~= nil)
wow.state.groupSize = nil
expect("Gruppen-Probe ohne Fehler", #wow.errors, 0)

-- LT-554: Kampfzustand beim Login und Abstand bis PLAYER_REGEN_DISABLED stehen im Log
wow.state.combatLockdown = true
wow.login()
wow.state.combatLockdown = false
expectTrue("Login-Probe: Sperre beim Login", hasLine('"event":"LT554.changelog.loginCombat"') ~= nil
  and hasLine('"lockdown":"true"') ~= nil)
wow.fire("PLAYER_REGEN_DISABLED")
expectTrue("Login-Probe: Abstand zum Kampfbeginn", hasLine('"regenDisabledAfter":0') ~= nil)
expect("Login-Probe ohne Fehler", #wow.errors, 0)
