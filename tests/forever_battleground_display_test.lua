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
-- Fenster: Name links, Wartezeit und Schätzung rechtsbündig in eigenen Spalten
local rows = Display.QueueRows()
expect("Zeile: Name", rows[1].name, "Warsongschlucht")
expect("Zeile: Wartezeit", rows[1].waited, "1:05")
expect("Zeile: Schätzung", rows[1].estimate, string.format(L.BG_QUEUE_ESTIMATE, "3:00"))
state.battlefieldQueues = { queue, { status = "queued", mapName = "Arathibecken", waited = 754000, estimated = 1281000 } }
tick()
rows = Display.QueueRows()
expect("zwei Zeilen", #rows, 2)
expect("Wartezeiten in einer Spalte", rows[2].waitedRight, rows[1].waitedRight)
-- Balken gegen die Schätzung (LT-624): Füllung = Wartezeit / Schätzung, gedeckelt; überfällig = volle Füllung
expectNear("Füllung 65/180", rows[1].fill, 65 / 180, 0.001)
expect("nicht überfällig", rows[1].overdue, false)
expect("Kopf draußen: Abschnitt Warteschlange", Display.Title(), L.BG_QUEUE_HEADER)
state.battlefieldQueues = { queue, { status = "queued", mapName = "Alteractal", waited = 600000, estimated = 300000 } }
tick()
rows = Display.QueueRows()
expect("überfällig: Füllung voll", rows[2].fill, 1)
expect("überfällig: markiert", rows[2].overdue, true)
expect("überfällig: Zeiten", rows[2].waited .. " " .. rows[2].estimate, "+10:00 " .. string.format(L.BG_QUEUE_ESTIMATE, "5:00"))
state.battlefieldQueues = { queue }

queue.estimated = 0
tick()
expect("ohne Schätzung nur Wartezeit", Display.Text(), string.format(L.BG_QUEUE_LINE, "Warsongschlucht", "1:05"))
rows = Display.QueueRows()
expect("ohne Schätzung: leere Spalte", rows[1].estimate, "")
expect("ohne Schätzung: keine Füllung", rows[1].fill, 0)

queue.status = "confirm"
tick()
expect("confirm ohne Restzeit: keine Zeile", Display.Shown(), false)

-- Einlass bereit (LT-622): grüner Countdown-Balken vorn, Ton einmal bei 10 s
local played = {}
function PlaySound(id) table.insert(played, id) end
queue.expiration = 40
tick(0)
rows = Display.QueueRows()
expect("bereit: Name", rows[1].name, string.format(L.BG_QUEUE_READY, "Warsongschlucht"))
expect("bereit: Restzeit", rows[1].waited, "0:40")
expectNear("bereit: Füllung", rows[1].fill, 1, 0.001)
tick(20)
queue.expiration = 20
tick(0)
expectNear("bereit: Füllung sinkt", Display.QueueRows()[1].fill, 0.5, 0.001)
expect("noch kein Ton", #played, 0)
queue.expiration = 9
tick(0)
expect("Ton bei 10 s", #played, 1)
expect("bereit: dringend", Display.QueueRows()[1].overdue, true)
queue.expiration = 8
tick(0)
expect("Ton nur einmal", #played, 1)
queue.expiration = 0
tick(0)
expect("Einladung weg: verborgen", Display.Shown(), false)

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
expect("Kopf im Schlachtfeld: Kartenname", Display.Title(), "Arathibecken")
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

-- Geistheiler (LT-623): nur als Geist im Schlachtfeld
state.spiritHealerTime = 12
tick(0)
expect("lebendig: keine Welle", #Display.QueueRows(), 0)
state.dead = true
tick(0)
expect("tot: Wellenbalken", Display.QueueRows()[1].name, L.BG_SPIRIT_HEALER)
expect("tot: Restzeit", Display.QueueRows()[1].waited, "0:12")
state.dead = false

-- Einklappen (LT-628): nur Kopfzeile mit Spielstand, Zustand bleibt im Rahmeneintrag
state.matchState, state.battlefieldWinner = 3, nil
state.areaPois = { [MAP] = { { id = 1, name = "Stallungen", timed = true, seconds = 50 } } }
refresh()
expect("ausgeklappt: Ziel sichtbar", #Display.Bars(), 1)
Display.ToggleCollapsed()
expect("eingeklappt", Display.IsCollapsed(), true)
expect("eingeklappt: keine Balken", #Display.Bars(), 0)
expect("eingeklappt: Fenster bleibt", Display.Shown(), true)
-- eingeklappt bleibt die Geistheiler-Welle (dringend) sichtbar
state.dead = true
tick(0)
expect("eingeklappt: Wellenbalken bleibt", #Display.QueueRows(), 1)
state.dead = false
tick(0)
expect("eingeklappt: sonst keine Zeilen", #Display.QueueRows(), 0)
expectTrue("eingeklappt gespeichert", addon.db.bgDisplayCollapsed)
addon.Frames.Reset("battleground")
expect("Rahmen-Reset behält Einklappen", Display.IsCollapsed(), true)
Display.ToggleCollapsed()
expect("wieder ausgeklappt", #Display.Bars(), 1)
state.areaPois = nil

-- Draußen ohne Warteschlange: verborgen
state.instance = nil
tick()
Display.ToggleCollapsed()
expect("draußen: Klick ändert nichts", addon.db.bgDisplayCollapsed, false)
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
state.itemIcons[20558] = 133784  -- Symbol im Fenster, nicht im Text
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

-- Vorschau im echten Schlachtfeld wird abgelehnt: eigene Meldung statt "Vorschau beendet"
state.instance = { name = "Warsongschlucht", type = "pvp" }
wow.printed = {}
SlashCmdList.BATTLETIME("preview av")
local refused, ended = 0, 0
for _, line in ipairs(wow.printed) do
  if line:find(L.BT_PREVIEW_UNAVAILABLE, 1, true) then refused = refused + 1 end
  if line:find(L.BT_PREVIEW_OFF, 1, true) then ended = ended + 1 end
end
expect("Vorschau im Schlachtfeld: Meldung", refused, 1)
expect("keine falsche Meldung 'beendet'", ended, 0)
local hasPreview = false
for _, item in ipairs(addon.Frames.Get("battleground").quickMenu()) do if item.label == "BT_PREVIEW" then hasPreview = true end end
expect("Schnellmenü: keine Vorschau im Schlachtfeld", hasPreview, false)
expect("keine Lua-Fehler", #wow.errors, 0)
