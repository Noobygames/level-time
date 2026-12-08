-- Schlachtfeld-Anzeige (LT-592, WoW Forever): Warteschlange, Vorbereitung mit Countdown, Dauer, Ziele mit Zeit,
-- Ende mit Sieger; ohne Inhalt bleibt das Fenster verborgen.
local L = addon.L
local Display = battleTime.BattlegroundDisplay
local state = wow.state

local MAP = 1366
C_Map = { GetBestMapForUnit = function() return MAP end }

wow.login({ level = 20 })

-- Ein Takt der Anzeige (ns.Every läuft ab einer Sekunde); tick lässt zusätzlich Spielzeit vergehen
local function refresh() wow.update(1) end
local function tick(seconds)
  wow.advance(seconds or 1)
  refresh()
end

local queue = { status = "queued", mapName = "Warsongschlucht", waited = 65000, estimated = 180000 }
state.battlefieldQueues = { queue }

-- Aus (Standard): nichts angezeigt
expect("Standard aus", addon.db.bgDisplay, false)
tick()
expect("aus: verborgen", Display.Shown(), false)

addon.Set("bgDisplay", true)
tick()
expect("Warteschlange: sichtbar", Display.Shown(), true)
expect("Warteschlangenzeile", Display.Text(), string.format(L.BG_QUEUE_LINE_ESTIMATE, "Warsongschlucht", "1:05", "3:00"))

queue.estimated = 0
tick()
expect("ohne Schätzung nur Wartezeit", Display.Text(), string.format(L.BG_QUEUE_LINE, "Warsongschlucht", "1:05"))

queue.status = "confirm"
tick()
expect("confirm: Bereit-Timer zuständig, keine Zeile", Display.Shown(), false)

queue.status, queue.suspend = "queued", true
tick()
expect("gesperrt: keine Zeile", Display.Shown(), false)

queue.suspend = nil
addon.Set("bgDisplayQueue", false)
tick()
expect("Warteschlange abgeschaltet", Display.Shown(), false)
addon.Set("bgDisplayQueue", true)
state.battlefieldQueues = {}
tick()
expect("leer: verborgen", Display.Shown(), false)

-- Im Schlachtfeld: Vorbereitung mit Countdown
state.instance = { name = "Arathibecken", type = "pvp" }
state.matchState = 2
wow.fire("START_TIMER", 0, 60, 120)
refresh()
expect("Vorbereitung", Display.Text(), string.format(L.BG_STATE_PREPARING_TIME, "1:00"))
tick(30)
expect("Countdown läuft", Display.Text(), string.format(L.BG_STATE_PREPARING_TIME, "0:30"))
wow.fire("START_TIMER", 1, 5, 5)
refresh()
expect("anderer Timer-Typ ignoriert", Display.Text(), string.format(L.BG_STATE_PREPARING_TIME, "0:30"))

-- Läuft: Dauer und Ziele nach Restzeit, Punkt ohne Zeit entfällt
state.matchState, state.matchDuration = 3, 125
state.areaPois = { [MAP] = {
  { id = 1, name = "Stallungen", timed = true, seconds = 50 },
  { id = 2, name = "Mine", timed = false, seconds = 10 },
  { id = 3, name = "Schmiede", timed = true, seconds = 20 },
} }
refresh()
expect("Läuft mit Zielen", Display.Text(), table.concat({
  string.format(L.BG_STATE_RUNNING, "2:05"),
  string.format(L.BG_OBJECTIVE_LINE, "Schmiede", "0:20"),
  string.format(L.BG_OBJECTIVE_LINE, "Stallungen", "0:50"),
}, "\n"))
local objectiveBars = Display.Bars()
expect("Ziele als kleine Balken", #objectiveBars, 2)
expect("Balken kürzeste zuerst", objectiveBars[1]:GetText(), "Schmiede 0:20")
addon.Set("bgDisplayObjectives", false)
refresh()
expect("Ziele abgeschaltet: keine Balken", #Display.Bars(), 0)
expect("Ziele abgeschaltet", Display.Text(), string.format(L.BG_STATE_RUNNING, "2:05"))
addon.Set("bgDisplayObjectives", true)

-- Ende mit Sieger bzw. Unentschieden
state.matchState, state.battlefieldWinner = 5, 1
state.areaPois = nil
refresh()
expect("Ende mit Sieger", Display.Text(), string.format(L.BG_STATE_ENDED_WINNER, L.THEME_ALLIANCE))
state.battlefieldWinner = 255
refresh()
expect("Ende ohne Sieger", Display.Text(), L.BG_STATE_ENDED)

-- Draußen ohne Warteschlange: verborgen
state.instance = nil
tick()
expect("draußen verborgen", Display.Shown(), false)

-- Edit-Modus: Vorschau auch bei ausgeschalteter Anzeige
addon.Set("bgDisplay", false)
addon.Frames.Get("battleground").preview(true)
expect("Vorschau sichtbar", Display.Shown(), true)
addon.Frames.Get("battleground").preview(false)
expect("Vorschau aus", Display.Shown(), false)

-- Marken (LT-600): Zähler je Schlachtfeld samt Zuwachs der Sitzung und Rate je Stunde Schlachtfeldzeit
addon.Set("bgDisplay", true)
state.instance = { name = "Arathibecken", type = "pvp" }
state.matchState = 3
state.matchDuration = 65
state.itemCounts = { [20558] = 1 }
tick()
expectTrue("Singular: +1 Marke", Display.Text():find(string.format(L.BG_MARKS_GAINED_ONE, 1), 1, true))
state.itemCounts = { [20558] = 12, [20559] = 7 }  -- Ausgangswert der Sitzung war 0: 12 + 7 zählen als Zuwachs (19)
tick()
expectTrue("Zählerzeile", Display.Text():find(string.format(L.BG_MARKS_LINE, L.BG_MARK_WSG .. " 12 · " .. L.BG_MARK_AB .. " 7"), 1, true))
state.itemCounts[20559] = 10
wow.fire("BAG_UPDATE_DELAYED")
tick()
expectTrue("Zuwachs der Sitzung", Display.Text():find(string.format(L.BG_MARKS_GAINED, 22), 1, true))
state.itemCounts[20559] = 8  -- ausgegeben: Zuwachs bleibt
wow.fire("BAG_UPDATE_DELAYED")
tick()
expectTrue("Ausgeben senkt den Zuwachs nicht", Display.Text():find(string.format(L.BG_MARKS_GAINED, 22), 1, true))
tick(600)
state.itemCounts[20558] = 14
wow.fire("BAG_UPDATE_DELAYED")
tick()
expectTrue("Rate je Stunde nach 5 Minuten", Display.Text():find("%+24 .-%d+%.%d"))
addon.Set("bgDisplayMarks", false)
tick()
expect("Schalter aus: keine Markenzeile", Display.Text():find(L.BG_MARK_WSG, 1, true), nil)
addon.Set("bgDisplayMarks", true)
expect("keine Lua-Fehler (Marken)", #wow.errors, 0)

expect("keine Lua-Fehler", #wow.errors, 0)
