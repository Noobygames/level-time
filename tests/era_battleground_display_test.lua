-- Schlachtfeld-Anzeige (LT-592, Classic Era): ohne C_PvP-Spielstand und C_AreaPoiInfo nur die Warteschlange, ohne Fehler.
local L = addon.L
local Display = battleTime.BattlegroundDisplay
local state = wow.state

expect("Era: kein C_PvP", C_PvP, nil)
expect("Era: kein C_AreaPoiInfo", C_AreaPoiInfo, nil)

wow.login({ level = 20 })
addon.Set("bgDisplay", true)
state.battlefieldQueues = { { status = "queued", mapName = "Warsongschlucht", waited = 125000, estimated = 0 } }
wow.advance(1)
wow.update(1)
expect("Warteschlangenzeile", Display.Text(), string.format(L.BG_QUEUE_LINE, "Warsongschlucht", "2:05"))

-- Im Schlachtfeld: Countdown gibt es (eigener Startbalken, LT-812), Spielstand und Ziele nicht
state.instance = { name = "Warsongschlucht", type = "pvp" }
wow.fire("START_TIMER", 0, 90, 120)
wow.advance(1)
wow.update(1)
expectTrue("Schlachtfeld ohne Spielstand: Warteschlange",
  Display.Text():find(string.format(L.BG_QUEUE_LINE, "Warsongschlucht", "2:05"), 1, true))
expectTrue("Era: Startbalken", Display.Text():find(L.BG_STATE_PREPARING, 1, true))
-- Marken (LT-600): Era kennt die Gegenstände; Zähler und Zuwachs (Ausgangswert der Sitzung war 0)
state.itemCounts = { [20558] = 4 }
wow.fire("BAG_UPDATE_DELAYED")
wow.advance(1)
wow.update(1)
expectTrue("Era: Markenzeile", Display.Text():find(string.format(L.BG_MARKS_LINE, L.BG_MARK_WSG .. " 4"), 1, true))
state.itemCounts[20558] = 6
wow.fire("BAG_UPDATE_DELAYED")
wow.advance(1)
wow.update(1)
expectTrue("Era: Zuwachs", Display.Text():find(string.format(L.BG_MARKS_GAINED, 6), 1, true))
expect("keine Lua-Fehler", #wow.errors, 0)
