-- Schiffs- und Zeppelin-Rundkurse aus den Spieldaten (Roadmap 459, Assist/TransportPaths.lua): Zuordnung der
-- gelernten Anleger über die Weltposition, Tempo aus einer gelernten Periode, daraus Fahrzeit und Phase der
-- Gegenrichtung; bekannte Zeppelinmeister ohne /lt transport master; Beschriftung für die Weltkarte.
local L = addon.L

-- Rundkurs Orgrimmar <-> Undercity (TaxiPath 302 in Forever): je 60 s Liegezeit
addon.TransportData = { paths = { [302] = {
  { continent = 1, x = 1318, y = -4658, wait = 60, next = 3300 },
  { continent = 0, x = 2062, y = 293, wait = 60, next = 2389 },
} } }

local mapNames = { [1454] = "Orgrimmar", [1420] = "Tirisfal Glades" }
-- Weltposition je Karte (Kontinent, x, y), wie C_Map.GetWorldPosFromMapPos sie liefert; Achsen vertauscht, um die
-- Prüfung beider Reihenfolgen abzudecken
local world = { [1454] = { 1, -4650, 1310 }, [1420] = { 0, 290, 2060 } }
local here = { map = 1454, x = 0.45, y = 0.60 }
C_Map = {
  GetBestMapForUnit = function() return here.map end,
  GetMapInfo = function(mapID) return { name = mapNames[mapID] } end,
  GetPlayerMapPosition = function(mapID)
    if mapID ~= here.map then return nil end
    return { GetXY = function() return here.x, here.y end }
  end,
  GetWorldPosFromMapPos = function(mapID)
    local entry = world[mapID]
    return entry[1], { GetXY = function() return entry[2], entry[3] end }
  end,
}
CreateVector2D = function(x, y) return { x = x, y = y } end

wow.login({ level = 20 })
addon.Set("transportTimers", true)
local Transports, Paths, Display = addon.Transports, addon.TransportPaths, addon.TransportDisplay

local function tick() wow.update(1) end
local function placeAt(map, x, y) here.map, here.x, here.y = map, x, y end

-- Eine Fahrt Orgrimmar -> Tirisfal (Abfahrt bei departAt, Ankunft am Anleger rideSeconds später): legt beide
-- Anleger und die Gegenrichtung an
local function ride(departAt, rideSeconds)
  wow.state.moving = false
  placeAt(1454, 0.45, 0.60)
  tick()
  wow.advance(math.max(Transports.STAND_MIN_SECONDS, departAt + 1 - Transports.Now()))
  placeAt(1454, 0.46, 0.60)
  tick()
  wow.advance(rideSeconds - 1)
  wow.fire("PLAYER_LEAVING_WORLD")
  placeAt(1420, 0.60, 0.50)
  tick()
  wow.advance(Transports.STAND_MIN_SECONDS)
  tick()
end

-- Roadmap 482: Tempo im Spiel 5689 Yards / (300 s - 120 s Liegezeit); Fahrt 3300 Yards = 104 s
local SPEED = 5689 / 180
local first = Transports.Now() + 10
ride(first, 104)
local data = Transports.Data()
local route, reverse = data.routes["302:1>2"], data.routes["302:2>1"]
expectTrue("Strecke gelernt", route ~= nil and route.syncAt == first)
expect("Fahrzeit gemessen", route.rideTime, 104)
expectTrue("Gegenrichtung angelegt", reverse ~= nil and #reverse.samples == 0)

local match = Paths.Match(route)
expectTrue("Rundkurs zugeordnet", match ~= nil and match.id == 302 and match.from == 1 and match.to == 2)
expectNear("Tempo aus der Fahrzeit", Paths.Speed(), 3300 / 104, 0.001)
local estimate = Paths.Period(route)
expectNear("Periode nach einer Fahrt geschätzt", estimate, 120 + 5689 * 104 / 3300, 0.001)
expectTrue("Vorhersage nach einer Fahrt", Transports.SecondsToDeparture(route) ~= nil
  and Transports.SecondsToDeparture(reverse) ~= nil)

-- Zweite Fahrt eine Stunde (12 Zyklen) später: die Schätzung zählt die Zyklen, die Periode wird genau
ride(first + 12 * 300, 104)
expect("Periode aus weit auseinanderliegenden Fahrten", route.period, 300)
-- Zu viele Zyklen für eine geschätzte Periode: mehrdeutig, keine Periode
expect("Schätzung zählt keine 40 Zyklen", select(3, Transports.EstimatePeriod({ 0, 40 * 300 }, estimate,
  estimate * Transports.PERIOD_TOLERANCE)), false)
expectNear("Tempo aus der Periode", Paths.Speed(), SPEED, 0.001)
route.period, route.rideTime = nil, nil
expect("ohne Periode und Fahrzeit kein Tempo", Paths.Speed(), nil)
expect("ohne Tempo keine Gegenrichtung", Transports.SecondsToDeparture(reverse), nil)

-- Periode bekannt (z.B. geteilt): Tempo = 5689 Yards / (300 - 120) s
route.period = 300
expectNear("Tempo", Paths.Speed(), 5689 / 180, 0.001)
expectNear("Periode der Gegenrichtung", Paths.Period(reverse), 300, 0.001)
expectNear("Fahrzeit aus den Daten", Paths.Travel(route), 3300 / (5689 / 180), 0.001)
local expectedReverse = route.syncAt + Paths.Travel(route) + 60
local now = Transports.Now()
local cycles = math.max(0, math.ceil((now - expectedReverse) / 300))
expectNear("Abfahrt der Gegenrichtung", Transports.SecondsToDeparture(reverse), expectedReverse + cycles * 300 - now, 0.01)

-- Bekannter Zeppelinmeister am Anleger: ohne /lt transport master zugeordnet, Text "Ziel: Abfahrt"
local plate = CreateFrame("Frame")
C_NamePlate = { GetNamePlateForUnit = function() return plate end }
wow.state.units.nameplate1 = { name = "Zapetta", guid = "Creature-0-4379-0-1-9566-00001A2B3C" }
wow.fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
expect("Meister erkannt", data.docks["302:2"].npcIds[1], 9566)
local plateText = Display.PlateText("nameplate1")
expectTrue("Plakette: Ziel und Abfahrt", plateText ~= nil
  and plateText:find(string.format(L.TRANSPORT_TO, "Orgrimmar", ""), 1, true) ~= nil)

-- Weltkarte: Symbol am Anleger der gezeigten Karte, Tooltip "Nach Orgrimmar: ..."
local points = addon.TransportWorldMap.PointsOn(1420)
expectTrue("Weltkarte: Symbol am Anleger", #points == 1 and points[1].x == data.docks["302:2"].x)
GameTooltip._lines = nil
addon.TransportDisplay.ShowTooltip(UIParent, points[1].dockKeys)
local tooltipLines = GameTooltip._lines or {}
expect("Tooltip: Name des Anlegers", tooltipLines[1], "Tirisfal Glades")
local tooltipText = table.concat(tooltipLines, "\n")
expectTrue("Tooltip: Ziel und Zeit", tooltipText:find(string.format(L.TRANSPORT_TO, "Orgrimmar", ""), 1, true) ~= nil)
expectTrue("Tooltip: Herkunft und Ankunft", tooltipText:find(string.format(L.TRANSPORT_FROM, "Orgrimmar", ""), 1, true) ~= nil)
-- Weltkarte, zweiter Turm in Tirisfal (nach Grom'gol): zwei Symbole mit eigener Farbe und Zielname, auseinandergeschoben
local tower = data.docks["302:2"]
data.docks["301:2"] = { mapID = tower.mapID, x = tower.x - 0.004, y = tower.y, name = tower.name }
data.docks["301:1"] = { mapID = 1434, x = 0.3, y = 0.7, name = "Stranglethorn Vale" }
local towers = addon.TransportWorldMap.PointsOn(1420)
expect("zwei Türme: zwei Symbole", #towers, 2)
local byDock = {}
for _, point in ipairs(towers) do byDock[point.dockKeys[1]] = point end
expect("Ziel Orgrimmar", byDock["302:2"].label, data.docks["302:1"].name)
expect("Ziel Grom'gol", byDock["301:2"].label, "Stranglethorn Vale")
expectTrue("eigene Farben", byDock["302:2"].tint ~= byDock["301:2"].tint)
expectTrue("auseinandergeschoben (westlicher Turm nach links)", byDock["301:2"].nudgeX < 0 and byDock["302:2"].nudgeX > 0)
expect("Beschriftung außen", byDock["301:2"].labelSide, "LEFT")
data.docks["301:2"], data.docks["301:1"] = nil, nil
expect("ein Turm: ohne Zielname", addon.TransportWorldMap.PointsOn(1420)[1].label, nil)
-- Zwei Anleger dicht beieinander (Zeppelintürme in Tirisfal): ein Symbol mit beiden; weit auseinander: zwei Symbole
local merged = addon.TransportDisplay.Merge({ { key = "301:2", x = 0.605, y = 0.588 }, { key = "302:2", x = 0.607, y = 0.590 },
  { key = "285:1", x = 0.31, y = 0.30 } }, "key", "x", "y", 0.025, 0.025)
expect("dicht beieinander: zusammengefasst", #merged, 2)
expect("beide Anleger im Symbol", table.concat(merged[1].dockKeys, ","), "301:2,302:2")
-- Spieldaten-Halte in Yards: Tirisfal-Türme 58 Yards, Durotar-Türme 51 Yards auseinander, Grom'gol zu Beutebucht weit
local yards = addon.TransportDisplay.MERGE_YARDS
local stops = addon.TransportDisplay.Merge({ { key = "301:2", n = 2063, w = 235 }, { key = "302:2", n = 2062, w = 293 },
  { key = "285:2", n = 1361, w = -4631 }, { key = "302:1", n = 1318, w = -4658 } }, "key", "n", "w", yards, yards)
expect("Türme je Ort ein Symbol", #stops, 2)
expect("Durotar: beide Türme", table.concat(stops[2].dockKeys, ","), "285:2,302:1")
addon.Set("transportWorldMap", false)
expect("Weltkarte aus", #addon.TransportWorldMap.PointsOn(1420), 0)

-- LT-806: alte Daten (Schlüssel = Zonenname) werden auf Pfad und Halt umgesetzt; was keinem Pfad gehört, entfällt
local old = Transports.Data()
local at = Transports.Now() - 100
old.docks = {
  Orgrimmar = { mapID = 1454, x = 0.45, y = 0.60, npcIds = { 9564 } },
  ["Tirisfal Glades"] = { mapID = 1420, x = 0.60, y = 0.50, npcIds = {} },
  Phantom = { mapID = 9999, x = 0.5, y = 0.5, npcIds = {} },
}
old.routes = {
  ["Orgrimmar>Tirisfal Glades"] = { from = "Orgrimmar", to = "Tirisfal Glades", kind = "unknown", syncAt = at,
    period = 300, rideTime = 104, samples = { at - 300, at } },
  ["Phantom>Orgrimmar"] = { from = "Phantom", to = "Orgrimmar", kind = "unknown", syncAt = at, samples = { at } },
}
old.version = nil
Transports.Migrate()
local migrated = Transports.Data()
expect("Version gesetzt", migrated.version, Transports.DATA_VERSION)
local converted = migrated.routes["302:1>2"]
expectTrue("Strecke umgesetzt", converted ~= nil and converted.syncAt == at and converted.period == 300
  and converted.rideTime == 104 and #converted.samples == 2 and converted.kind == "zeppelin")
local routeTotal = 0
for _ in pairs(migrated.routes) do routeTotal = routeTotal + 1 end
expect("Phantomstrecke entfällt", routeTotal, 1)
expect("Meister blieb am Anleger", migrated.docks["302:1"].npcIds[1], 9564)
expect("Name des Anlegers", migrated.docks["302:1"].name, "Orgrimmar")
expect("Phantomanleger entfällt", migrated.docks.Phantom, nil)
Transports.Migrate()
expect("zweiter Lauf ändert nichts", migrated.routes["302:1>2"], converted)

expect("keine Fehler", #wow.errors, 0)
