-- Schiffe und Zeppeline (Roadmap 440, LT-806, WoW Forever, echte Halte der Spieldaten): Abfahrt nur an einem Halt (Reiten,
-- Aufzug, Flug zählen nicht), Ankunft nur an einem anderen Halt desselben Pfads, Periode lernen, Vorhersage, Minimap-Pins
-- (auch am Rand), Text über dem Transportmeister, Tooltip-Zeile, Weltkarte (auch Kontinent), Teilen per Addon-Nachricht
-- ohne Sprachabhängigkeit samt Ablehnung schlechter Daten.
local L = addon.L

-- Karten-API: Position und Name der Karte steuert der Test; Weltpositionen kommen aus den erzeugten Kartenbereichen
local mapNames = { [1411] = "Durotar", [1420] = "Tirisfal Glades", [1434] = "Stranglethorn Vale",
  [1415] = "Eastern Kingdoms", [1439] = "Darkshore", [1438] = "Teldrassil", [1414] = "Kalimdor" }
local mapTypes = { [1415] = 2, [1414] = 2 }  -- Enum.UIMapType.Continent; ohne Eintrag kein Kartentyp
local here = { map = 1411, x = 0.45, y = 0.60 }
C_Map = {
  GetBestMapForUnit = function() return here.map end,
  GetMapInfo = function(mapID) return { name = mapNames[mapID], mapType = mapTypes[mapID] } end,
  GetPlayerMapPosition = function(mapID)
    if mapID ~= here.map then return nil end
    return { GetXY = function() return here.x, here.y end }
  end,
}
local function placeAt(map, x, y) here.map, here.x, here.y = map, x, y end
-- Kartenposition des Halts index von Pfad path (Spieldaten) auf der Zonenkarte mapID: { map, x, y }
local function stopPos(mapID, path, index)
  local stop = addon.TransportData.paths[path][index]
  local x, y = addon.MapCoords.WorldToMap(mapID, stop.x, stop.y)
  return { mapID, x, y }
end

-- Tooltip wie in Assist/Tooltip.lua: Post-Call des Tooltip-Datensystems
local postCalls = {}
Enum = Enum or {}
Enum.TooltipDataType = { Unit = 2 }
-- Wie im Client: mehrere Post-Calls je Art (auch Assist/Tooltip.lua hängt sich an)
TooltipDataProcessor = { AddTooltipPostCall = function(kind, fn)
  postCalls[kind] = postCalls[kind] or {}
  table.insert(postCalls[kind], fn)
end }
local tooltipUnit, tooltipLines = nil, {}

-- Pins der Minimap (Parent Minimap) mit Anlegername
local minimapFrames = {}
local realCreate = CreateFrame
CreateFrame = function(kind, name, parent, ...)
  local frame = realCreate(kind, name, parent, ...)
  if parent == Minimap then table.insert(minimapFrames, frame) end
  return frame
end
local function shownPins()
  local list = {}
  for _, pin in ipairs(minimapFrames) do
    if pin:IsShown() and rawget(pin, "dockName") then table.insert(list, pin) end
  end
  return list
end
function GameTooltip:GetUnit() return tooltipUnit and "Name", tooltipUnit end
function GameTooltip:AddLine(text) table.insert(tooltipLines, text) end

wow.login({ level = 20 })
local Transports, Display = addon.Transports, addon.TransportDisplay
expect("Flavor", addon.Client.Flavor(), "forever")
expectTrue("verfügbar", Transports.IsAvailable())

local function tick() wow.update(1) end

local DUROTAR, TIRISFAL = stopPos(1411, 302, 1), stopPos(1420, 302, 2)
local ELSEWHERE = { 1411, 0.45, 0.30 }  -- Durotar, weit weg von jedem Halt

-- Aus: nichts wird beobachtet oder angezeigt
placeAt(unpack(DUROTAR))
tick()
placeAt(DUROTAR[1], DUROTAR[2] + 0.01, DUROTAR[3])
tick()
expect("aus: keine Fahrt", Transports.Ride(), nil)
expect("aus: keine Strecken", next(Transports.Data().routes), nil)

addon.Set("transportTimers", true)
expect("Standard Minimap", addon.db.transportMinimap, true)

-- Eine Fahrt: stehen, Transport fährt los, Ladebild, nach dem Ladebild noch 10 s Anflug, dann liegt er am Ziel
local function ride(departureAt, from, to)
  wow.state.moving = false
  placeAt(from[1], from[2], from[3])
  tick()
  wow.advance(math.max(Transports.STAND_MIN_SECONDS, departureAt - Transports.Now()))
  placeAt(from[1], from[2] + 0.01, from[3])
  tick()
  expectTrue("Fahrt beginnt", Transports.Ride() ~= nil)
  wow.advance(50)
  wow.fire("PLAYER_LEAVING_WORLD")
  placeAt(to[1], to[2] - 0.08, to[3])
  tick()
  wow.advance(10)
  placeAt(to[1], to[2], to[3])
  tick()
  expectTrue("Anflug: Fahrt läuft noch", Transports.Ride() ~= nil)
  wow.advance(Transports.STAND_MIN_SECONDS)
  tick()
  expect("Fahrt beendet", Transports.Ride(), nil)
end

-- Reiten (IsPlayerMoving false) oder Aufzug abseits jedes Halts: keine Abfahrt
wow.state.moving = false
placeAt(unpack(ELSEWHERE))
tick()
wow.advance(Transports.STAND_MIN_SECONDS)
placeAt(ELSEWHERE[1], ELSEWHERE[2] + 0.01, ELSEWHERE[3])
tick()
expect("abseits eines Halts keine Abfahrt", Transports.Ride(), nil)
-- Hinweis auf mehrere Halte: derselbe Pfad am Start und am Ziel
expectTrue("Halte am Anleger", #addon.TransportPaths.StopsNear(DUROTAR[1], DUROTAR[2], DUROTAR[3]) >= 1)
expect("Zonenmitte ist kein Halt", addon.TransportPaths.StopNear(ELSEWHERE[1], ELSEWHERE[2], ELSEWHERE[3]), nil)

local base = Transports.Now() + 10
ride(base, DUROTAR, TIRISFAL)
expect("Debug-Zeile der Vorhersage nicht nötig", #wow.errors, 0)
local route = Transports.Data().routes["302:1>2"]
expectTrue("Strecke gelernt", route ~= nil)
expect("Abfahrt", route.syncAt, base - 1)
expect("Art aus dem Pfad", route.kind, "zeppelin")
expect("Pfad", route.path, 302)
expect("noch keine Periode", route.period, nil)
expect("Ziel-Anleger", Transports.Data().docks["302:2"].mapID, 1420)
expect("Name des Anlegers", Transports.Data().docks["302:2"].name, "Tirisfal Glades")
expect("Fahrzeit Anleger zu Anleger (nicht bis zum Ladebild)", route.rideTime, 61)
expect("Ziel-Anleger am Liegeplatz, nicht im Anflug", Transports.Data().docks["302:2"].x, TIRISFAL[2])
expectTrue("Gegenrichtung angelegt", Transports.Data().routes["302:2>1"] ~= nil)

-- Ein Flug nach der Abfahrt bricht die Fahrt ab; eine Landung an einem anderen Halt zählt nicht als Ankunft
wow.state.moving = false
placeAt(unpack(DUROTAR))
tick()
wow.advance(Transports.STAND_MIN_SECONDS)
placeAt(DUROTAR[1], DUROTAR[2] + 0.01, DUROTAR[3])
tick()
expectTrue("Fahrt beginnt", Transports.Ride() ~= nil)
wow.state.onTaxi = true
tick()
expect("Flug: Fahrt abgebrochen", Transports.Ride(), nil)
wow.state.onTaxi = false
placeAt(unpack(TIRISFAL))
wow.advance(60)
tick()
wow.advance(Transports.STAND_MIN_SECONDS)
tick()
expect("nach der Landung keine Fahrt", Transports.Ride(), nil)
expect("Probe unverändert", #route.samples, 1)

ride(base + 225, DUROTAR, TIRISFAL)
expect("Periode aus zwei Abfahrten", route.period, 225)
ride(base + 675, DUROTAR, TIRISFAL)  -- ein Vielfaches (3 Zyklen später; die Fahrzeit von 61 s schätzt die Periode auf 225 s)
expect("Periode bleibt", route.period, 225)

-- Vorhersage: nächste Abfahrt = syncAt + k * Periode
wow.advance(100)
local untilNext = Transports.SecondsToDeparture(route)
expect("nächste Abfahrt", (Transports.Now() + untilNext - route.syncAt) % 225, 0)
expectTrue("im Zyklus", untilNext >= 0 and untilNext <= 225)

-- Ein Abstand, der kein Vielfaches ist, ergibt keine Periode (Liste wird neu begonnen)
expect("Periode nicht erkennbar", Transports.EstimatePeriod({ 0, 240, 400 }, nil), nil)
expectNear("je Zyklus, ungerundet", Transports.EstimatePeriod({ 0, 241, 722 }, nil), 722 / 3, 0.01)
expect("zu kurz", Transports.EstimatePeriod({ 0, 20 }, nil), nil)

-- Minimap-Pins: ein Symbol je gelerntem Anleger des Kontinents (Durotar liegt auf Kalimdor, Tirisfal nicht), der
-- Countdown steht darunter; das alte Fenster gibt es nicht mehr
expect("kein Transportfenster mehr", addon.TransportDisplay.Shown, nil)
expect("kein Transport-Rahmen", _G[addon.GlobalName("Transport")], nil)
placeAt(unpack(DUROTAR))
wow.state.moving = false
wow.advance(1) wow.update(1)
local pinList = shownPins()
expect("ein Pin am Anleger", #pinList, 1)
expect("Pin-Anleger", pinList[1].dockName, "302:1")
-- Eigene Plaketten, Größe nach Bildschirmpixeln: 20 Einheiten bei Skalierung 1 und 1080 px Höhe = 28 px -> 32er Bild
local Icon = addon.TransportDisplay.Icon
expectTrue("Zeppelin-Anleger: eigene Luftschiff-Plakette", Icon("302:1", UIParent, 20):find("Transport\\Zeppelin32", 1, true) ~= nil)
expectTrue("Schiffsanleger: eigene Schiffs-Plakette", Icon("241:1", UIParent, 20):find("Transport\\Ship32", 1, true) ~= nil)
expectTrue("größer dargestellt: größeres Bild", Icon("302:1", UIParent, 40):find("Zeppelin64", 1, true) ~= nil)
GetPhysicalScreenSize = function() return 2560, 1440 end
expectTrue("1440p: 20 Einheiten = 38 px -> 64er Bild", Icon("302:1", UIParent, 20):find("Zeppelin64", 1, true) ~= nil)
GetPhysicalScreenSize = nil
expectTrue("riesig: größtes Bild", Icon("302:1", UIParent, 1000):find("Zeppelin256", 1, true) ~= nil)
local function clock(seconds) return addon.Format.Duration(seconds) end
expect("Pin-Countdown", pinList[1].text._text, clock(math.floor(Transports.SecondsToDeparture(route) + 0.5)))
wow.advance(5) wow.update(1)
expect("Countdown tickt", pinList[1].text._text, clock(math.floor(Transports.SecondsToDeparture(route) + 0.5)))
pinList[1]:GetScript("OnEnter")(pinList[1])
expectTrue("Tooltip nennt die Strecke", tooltipLines[#tooltipLines]:find("Tirisfal Glades", 1, true) ~= nil)
tooltipLines = {}

-- Zielanleger: eigener Pin auf dem anderen Kontinent, Abfahrt der Gegenrichtung aus den Spieldaten
placeAt(unpack(TIRISFAL))
wow.advance(1) wow.update(1)
pinList = shownPins()
expect("Pin am Ziel", #pinList, 1)
expect("Ziel-Anleger", pinList[1].dockName, "302:2")
expectTrue("Gegenrichtung mit Zeit", pinList[1].text._text ~= "?")

-- Ein weit entfernter Anleger (Darkshore -> Teldrassil, Kalimdor) erscheint als Randpin; Karte sofort aktuell
local far = stopPos(1439, 293, 1)
Transports.Record(293, setmetatable({ index = 1 }, { __index = { mapID = 1439, x = far[2], y = far[3], name = "Darkshore" } }),
  setmetatable({ index = 2 }, { __index = { mapID = 1438, x = 0.5, y = 0.5, name = "Teldrassil" } }), Transports.Now() - 90,
  Transports.Now() - 30)
placeAt(unpack(DUROTAR))
wow.advance(1) wow.update(1)
pinList = shownPins()
local farPin
for _, pin in ipairs(pinList) do if pin.dockName == "293:1" then farPin = pin end end
expectTrue("Randpin für den fernen Anleger", farPin ~= nil and farPin:GetAlpha() < 1)
expect("Randpin in voller Größe", farPin:GetWidth(), 20)
local state = addon.TransportMinimap.State()
expectTrue("Zustand: Kandidaten und gezeigte Pins", state.enabled and state.candidates >= 3 and state.shown >= 2
  and state.nearestYards ~= nil)
-- Wandert ein Anleger, kommt der Pin neu (Revision)
local revisionBefore = Transports.Revision()
Transports.Data().docks["293:1"].x = 0.1
Transports.Record(293, setmetatable({ index = 1 }, { __index = { mapID = 1439, x = far[2] + 0.05, y = far[3], name = "Darkshore" } }),
  setmetatable({ index = 2 }, { __index = { mapID = 1438, x = 0.5, y = 0.5, name = "Teldrassil" } }), Transports.Now() - 60,
  Transports.Now() - 20)
expectTrue("Revision steigt", Transports.Revision() > revisionBefore)
-- Zwei Anleger einer Zone bleiben getrennt: Grom'gol (285) und Beutebucht (241) liegen beide in Schlingendorntal
local stv = stopPos(1434, 285, 1)
local booty = stopPos(1434, 241, 2)
Transports.Record(285, setmetatable({ index = 1 }, { __index = { mapID = 1434, x = stv[2], y = stv[3], name = "Stranglethorn Vale" } }),
  setmetatable({ index = 2 }, { __index = { mapID = 1411, x = DUROTAR[2], y = DUROTAR[3], name = "Durotar" } }),
  Transports.Now() - 300, Transports.Now() - 200)
Transports.Record(241, setmetatable({ index = 1 }, { __index = { mapID = 1415, x = 0.5, y = 0.5, name = "Ratchet" } }),
  setmetatable({ index = 2 }, { __index = { mapID = 1434, x = booty[2], y = booty[3], name = "Stranglethorn Vale" } }),
  Transports.Now() - 300, Transports.Now() - 200)
local docks = Transports.Data().docks
expectTrue("zwei Anleger in einer Zone", docks["285:1"] ~= nil and docks["241:2"] ~= nil
  and docks["285:1"].name == docks["241:2"].name and docks["285:1"].x ~= docks["241:2"].x)
-- Weltkarte: Symbol am Anleger (Kontinent und Nachbarzonen rechnet Lib/MapPins.lua um)
addon.Set("transportWorldMap", true)
local tirisfal = addon.TransportWorldMap.PointsOn(1420)
expectTrue("Weltkarte Zone: Zeppelinsymbol", #tirisfal >= 1 and tirisfal[1].texture:find("Transport\\Zeppelin", 1, true) ~= nil)

addon.Set("transportMinimap", false)
wow.advance(1) wow.update(1)
expect("Minimap-Schalter aus: keine Pins", #shownPins(), 0)
addon.Set("transportMinimap", true)
placeAt(unpack(DUROTAR))
wow.advance(1) wow.update(1)
expectTrue("Minimap-Schalter an: Pins wieder da", #shownPins() >= 1)

-- Transportmeister: Ziel merken, Plakette und Tooltip
placeAt(unpack(DUROTAR))
wow.state.units.target = { name = "Frezza", guid = "Creature-0-4379-1-1-3149-00001A2B3C" }
SlashCmdList.LEVELTIMER("transport master")
expect("Meister gemerkt", Transports.Data().docks["302:1"].npcIds[1], 3149)
SlashCmdList.LEVELTIMER("transport master")
expect("nicht doppelt", #Transports.Data().docks["302:1"].npcIds, 1)
wow.state.units.target = nil
SlashCmdList.LEVELTIMER("transport master")
expect("ohne Ziel kein neuer Eintrag", #Transports.Data().docks["302:1"].npcIds, 1)

local plate = CreateFrame("Frame")
C_NamePlate = { GetNamePlateForUnit = function(unit) return unit == "nameplate1" and plate or nil end }
wow.state.units.nameplate1 = { name = "Frezza", guid = "Creature-0-4379-1-1-3149-00001A2B3C" }
wow.fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
local plateText = Display.PlateText("nameplate1")
local plateWant = string.format(L.TRANSPORT_TO, "Tirisfal Glades", "")
expectTrue("Plakette: Ziel und Abfahrt", plateText ~= nil and plateText:find(plateWant, 1, true) == 1)
wow.fire("NAME_PLATE_UNIT_REMOVED", "nameplate1")
expect("Plakette weg", Display.PlateText("nameplate1"), nil)

-- anderer NPC bekommt nichts
wow.state.units.nameplate2 = { name = "Wache", guid = "Creature-0-4379-1-1-9999-00001A2B3D" }
C_NamePlate.GetNamePlateForUnit = function() return plate end
wow.fire("NAME_PLATE_UNIT_ADDED", "nameplate2")
expect("fremder NPC ohne Text", Display.PlateText("nameplate2"), nil)
-- geheime GUID: kein Fehler, kein Text
wow.state.units.nameplate3 = { name = "Geheim", guid = wow.SECRET }
wow.fire("NAME_PLATE_UNIT_ADDED", "nameplate3")
expect("geheime GUID ohne Text", Display.PlateText("nameplate3"), nil)

addon.Set("transportNameplate", false)
wow.fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
expect("Plakette aus", Display.PlateText("nameplate1"), nil)
addon.Set("transportNameplate", true)

wow.state.units.mouseover = { name = "Frezza", guid = "Creature-0-4379-1-1-3149-00001A2B3C" }
local function hover(unit)
  tooltipUnit, tooltipLines = unit, {}
  for _, fn in ipairs(postCalls[Enum.TooltipDataType.Unit]) do fn(GameTooltip) end
  return tooltipLines
end
expectTrue("Tooltip-Zeile", #hover("mouseover") >= 1)
addon.Set("transportTooltip", false)
expect("Tooltip aus", #hover("mouseover"), 0)
addon.Set("transportTooltip", true)
wow.state.units.mouseover = { name = "Wache", guid = "Creature-0-4379-1-1-9999-00001A2B3D" }
expect("fremder NPC ohne Tooltip", #hover("mouseover"), 0)

-- Meister mit Titel (Forever: Schiffsmeister ohne bekannte NPC-ID) wird dem Anleger zugeordnet, an dem man steht
local titles = {}
C_TooltipInfo = { GetUnit = function(unit)
  local title = titles[unit]
  return { lines = { { leftText = "Name" }, { leftText = title or "Level 45" } } }
end }
expect("Titel gelesen", Transports.UnitTitle("mouseover"), "Level 45")
expectTrue("Meistertitel erkannt", Transports.IsMasterTitle("<Schiffsmeisterin>"))
expectTrue("kein Meistertitel", not Transports.IsMasterTitle("Level 45"))
wow.state.units.nameplate4 = { name = "Grizzlowe", guid = "Creature-0-4379-1-1-77001-00001A2B3E" }
titles.nameplate4 = "Schiffsmeister"
wow.fire("NAME_PLATE_UNIT_ADDED", "nameplate4")
expectTrue("Schiffsmeister per Titel gemerkt", Transports.DockOfNpc(77001) == "302:1")
expectTrue("Schiffsmeister: Plakette", Display.PlateText("nameplate4") ~= nil)
-- NPC ohne Meistertitel bleibt draußen
wow.state.units.nameplate5 = { name = "Wache", guid = "Creature-0-4379-1-1-77002-00001A2B3F" }
wow.fire("NAME_PLATE_UNIT_ADDED", "nameplate5")
expect("ohne Titel nicht gemerkt", Transports.DockOfNpc(77002), nil)
-- Meister an einem Anleger ohne gelernte Zeiten: Hinweis im Tooltip
placeAt(1434, 0.10, 0.10)
wow.state.units.mouseover = { name = "Grizzlowe", guid = "Creature-0-4379-1-1-77003-00001A2B40" }
titles.mouseover = "Schiffsmeister"
local hint = hover("mouseover")
expect("Hinweis: einmal mitfahren", hint[1], L.TRANSPORT_MASTER_UNLEARNED)
titles.mouseover = nil
C_TooltipInfo = nil

-- Teilen: gültige Phase wird übernommen, schlechte Daten werden abgelehnt
local function receive(body, sender, prefix)
  wow.fire("CHAT_MSG_ADDON", prefix or Transports.PREFIX, body, "GUILD", sender or "Friend-Realm")
end
local function routeCount() local n = 0 for _ in pairs(Transports.Data().routes) do n = n + 1 end return n end
local now = Transports.Now()
local count = routeCount()

expect("Teilen ist Standard", addon.db.transportShare, true)
addon.Set("transportShare", false)
receive(string.format("Q:295:1:2:%d:300", now - 30))
expect("ohne Teilen-Schalter nichts", routeCount(), count)
addon.Set("transportShare", true)
receive(string.format("P:The Barrens:Stranglethorn Vale:%d:300", now - 30))
expect("altes Nachrichtenformat ignoriert", routeCount(), count)
receive(string.format("Q:295:1:2:%d:300", now - 30))
local shared = Transports.Data().routes["295:1>2"]
expectTrue("geteilte Strecke", shared ~= nil)
expect("geteilte Phase", shared.syncAt, now - 30)
expect("geteilte Periode", shared.period, 300)
expect("als geteilt markiert", shared.sharedAt ~= nil, true)
expectTrue("Vorhersage aus geteilter Phase", Transports.SecondsToDeparture(shared) ~= nil)

local after = routeCount()
receive(string.format("Q:295:1:2:%d:5", now - 30))               -- Periode zu klein
receive(string.format("Q:295:1:2:%d:99999", now - 30))           -- Periode zu groß
receive(string.format("Q:295:1:2:%d:300", now + 5000))           -- Zukunft
receive(string.format("Q:295:1:2:%d:300", now - 10 * 86400))     -- zu alt
receive("Q:295:1:2:abc:300")                                     -- keine Zahl
receive(string.format("Q:295:1:1:%d:300", now))                  -- Start gleich Ziel
receive(string.format("Q:295:1:9:%d:300", now))                  -- Halt gibt es nicht
receive(string.format("Q:999:1:2:%d:300", now))                  -- Pfad gibt es nicht
receive(string.format("Q:293:2:1:%d:300", now), "Friend-Realm", "Fremd")  -- anderes Präfix
receive(string.format("Q:293:2:1:%d:300", now), wow.SECRET)      -- geheimer Absender
receive(string.format("Q:293:2:1:%d:300", now), "Testchar")      -- eigene Nachricht
expect("schlechte Daten abgelehnt", routeCount(), after)

receive(string.format("Q:295:1:2:%d:300", now - 100))
expect("ältere Phase überschreibt nicht", shared.syncAt, now - 30)
receive(string.format("Q:295:1:2:%d:301", now - 10))
expect("neuere Phase gilt", shared.syncAt, now - 10)
expect("neuere geteilte Periode ersetzt die fremde", shared.period, 301)
wow.fire("CHAT_MSG_ADDON", Transports.PREFIX, string.format("Q:295:1:2:%d:300", now), "WHISPER", "Fremder-Realm")
expect("Flüstern überschreibt nicht", shared.syncAt, now - 10)

-- LT-461: eine eigene, frische Messung ersetzt keine fremde Nachricht; eine alte eigene schon
shared.sharedAt = nil
receive(string.format("Q:295:1:2:%d:300", now - 5))
expect("eigene frische Messung bleibt", shared.syncAt, now - 10)
shared.syncAt = now - Transports.SHARE_MAX_AGE - 60
receive(string.format("Q:295:1:2:%d:300", now - 5))
expect("alte eigene Messung wird ersetzt", shared.syncAt, now - 5)

-- Senden: nach einer eigenen Fahrt geht die Phase an die Gilde
wow.state.inGuild = true

ride(base + 900, DUROTAR, TIRISFAL)
wow.advance(2)
tick()
local sent
for _, entry in ipairs(wow.addonMessages) do
  if entry.prefix == Transports.PREFIX then sent = entry end
end
expectTrue("Phase gesendet", sent ~= nil and sent.message:find("^Q:302:1:2:%d+:225$") ~= nil)

-- Abgleich: wächst die Gruppe, gehen alle frischen Phasen (auch geteilte) an die Gruppe; kleiner werden sendet nicht
local function drainQueue()
  for _ = 1, Transports.MAX_QUEUE + 1 do wow.update(Transports.SEND_INTERVAL) end
end
local function partyPhases()
  local found = {}
  for _, entry in ipairs(wow.addonMessages) do
    if entry.prefix == Transports.PREFIX and entry.chatType == "PARTY" then
      found[entry.message:match("^Q:([^:]+:[^:]+:[^:]+):")] = true
    end
  end
  return found
end
drainQueue()
wow.addonMessages = {}
wow.state.inGroup, wow.state.groupSize = true, 2
wow.fire("GROUP_ROSTER_UPDATE")
drainQueue()
local synced = partyPhases()
expectTrue("Abgleich: eigene Phase an Gruppe", synced["302:1:2"] == true)
expectTrue("Abgleich: geteilte Phase weitergegeben", synced["295:1:2"] == true)
wow.addonMessages = {}
wow.fire("GROUP_ROSTER_UPDATE")
wow.state.groupSize = 1
wow.fire("GROUP_ROSTER_UPDATE")
drainQueue()
expect("gleiche oder kleinere Gruppe: kein Abgleich", next(partyPhases()), nil)
wow.state.inGroup, wow.state.groupSize = false, nil

-- Hauptschalter aus: alles weg
addon.Set("transportTimers", false)
placeAt(unpack(DUROTAR))
tick()
wow.advance(1) wow.update(1)
expect("Schalter aus: keine Pins", #shownPins(), 0)
expect("keine Fehler", #wow.errors, 0)

-- Nach dem Ladebild liefert der Client erst die Kontinentkarte: warten, bis die Zone lesbar ist (Log 2026-11-09:
-- "Durotar>Östliche Königreiche"). Grom'gol (Pfad 285/301) nach Tirisfal (301)
local STV, TIRISFAL_301 = stopPos(1434, 301, 1), stopPos(1420, 301, 2)
addon.Set("transportTimers", true)
wow.state.moving = false
placeAt(STV[1], STV[2], STV[3])
tick()
wow.advance(Transports.STAND_MIN_SECONDS)
placeAt(STV[1], STV[2] + 0.01, STV[3])
tick()
expectTrue("Fahrt ab Schlingendorntal", Transports.Ride() ~= nil)
wow.advance(50)
wow.fire("PLAYER_LEAVING_WORLD")
placeAt(1415, 0.50, 0.50)
tick()
expectTrue("Kontinentkarte: Fahrt läuft weiter", Transports.Ride() ~= nil)
placeAt(TIRISFAL_301[1], TIRISFAL_301[2], TIRISFAL_301[3])
tick()
expectTrue("Zone lesbar, Ruhezeit läuft", Transports.Ride() ~= nil)
-- Spieler läuft sofort los: der letzte ruhige Punkt gilt als Ankunft
wow.advance(1)
wow.state.moving = true
tick()
wow.state.moving = false
expect("Losgelaufen: Fahrt beendet", Transports.Ride(), nil)
local stvRoute = Transports.Data().routes["301:1>2"]
expectTrue("Ziel ist der Halt des Pfads", stvRoute ~= nil)
expect("Fahrzeit bis zum ruhigen Punkt", stvRoute.rideTime, 51)
expect("kein Kontinent-Anleger", Transports.Data().docks["Eastern Kingdoms"], nil)
expect("keine Fehler", #wow.errors, 0)

-- LT-817: gebrochene Periode, 1 s Messfehler, Stunden später. Ohne "~" stimmt die Zeit auf wenige Sekunden, sonst liegt
-- sie im möglichen Fehler; wird er zu groß, gibt es keine Zeit mehr.
local TRUE_PERIOD = 309.6
local function at(mapID, x, name, index) return { mapID = mapID, x = x, y = 0.5, name = name, index = index } end
local function fresh() Transports.Data().routes = {} end
local t0 = Transports.Now() - 3 * 86400
local function observed(cycles, jitter) return math.floor(t0 + cycles * TRUE_PERIOD + 0.5) + jitter end
local function record(cycles, jitter)
  local departed = observed(cycles, jitter)
  -- 110 s Fahrt: die Spieldaten schätzen daraus ungefähr TRUE_PERIOD
  return Transports.Record(302, at(1411, 0.4, "Durotar", 1), at(1420, 0.4, "Tirisfal", 2), departed, departed + 110)
end
local function check(drifting, hours, label)
  local at_ = t0 + hours * 3600 + 100
  local shown, approximate = Transports.SecondsToDeparture(drifting, at_)
  if not shown then return "unknown" end
  local real = TRUE_PERIOD - (at_ - t0) % TRUE_PERIOD
  local off = math.abs((shown - real + TRUE_PERIOD / 2) % TRUE_PERIOD - TRUE_PERIOD / 2)
  if not approximate then expectTrue(label .. " " .. hours .. " h: als genau gezeigt, Abweichung " .. off, off <= 12) end
  return approximate and "approximate" or "exact"
end
fresh()
record(0, 0)
local drifting = record(1, 1)
expectTrue("ungerundete Periode mit Fehler", drifting.period ~= nil and drifting.periodError ~= nil)
expect("kurz danach genau", check(drifting, 0.1, "zwei Fahrten"), "exact")
expect("nach 2 h nur ungefähr", check(drifting, 2, "zwei Fahrten"), "approximate")
expect("nach 8 h unbekannt", check(drifting, 8, "zwei Fahrten"), "unknown")
expect("nach 24 h unbekannt", check(drifting, 24, "zwei Fahrten"), "unknown")
local before = drifting.period
record(575, 0)
expect("nicht zählbarer Abstand ändert die Periode nicht", drifting.period, before)
-- Zählbare Abstände verschärfen sie Schritt für Schritt
fresh()
for _, step in ipairs({ { 0, 0 }, { 1, 1 }, { 20, 0 }, { 200, -1 } }) do drifting = record(step[1], step[2]) end
expectNear("Periode verschärft", drifting.period, TRUE_PERIOD, 0.02)
expect("nach weiteren 8 h noch genau", check(drifting, 24, "lange Basis"), "exact")

-- Ungefähre Zeiten tragen "~" (Plakette, Tooltip, Minimap)
drifting.periodError = 3
drifting.syncAt = Transports.Now() - 3000
local approximateText = table.concat(Display.TextsFor("302:1", true), "\n")
expectTrue("Text mit ~", approximateText:find("~", 1, true) ~= nil)
expectTrue("Minimap mit ~", addon.TransportMinimap.CountdownText({ "302:1" }):find("~", 1, true) == 1)

-- Geteilt: gesendet wird in ganzen Sekunden (ältere Versionen)
drifting.period, drifting.syncAt = 309.6, Transports.Now() - 30
wow.state.inGuild, wow.addonMessages = true, {}
addon.Set("transportShare", true)
Transports.Share(drifting)
for _ = 1, Transports.MAX_QUEUE + 1 do wow.update(Transports.SEND_INTERVAL) end
local last = wow.addonMessages[#wow.addonMessages]
expect("ganze Sekunden im Format", last and last.message:match("^Q:302:1:2:%d+:(%d+)$"), "310")

-- LT-817: eine falsche geteilte Periode (zwei Runden statt einer) lässt sich ersetzen
fresh()
local later = Transports.Now()
receive(string.format("Q:295:1:2:%d:618", later - 300))
receive(string.format("Q:295:1:2:%d:309", later - 100))
expect("neuere geteilte ersetzt fremde", Transports.Data().routes["295:1>2"].period, 309)
-- auch eigene Fahrten ersetzen sie, schon beim ersten Widerspruch
fresh()
receive(string.format("Q:302:1:2:%d:618", later - 30))
record(0, 0)
drifting = record(1, 0)
expectNear("eigene Messung ersetzt fremde", drifting.period, TRUE_PERIOD, 1)
expect("jetzt eigene", Transports.IsForeign(drifting), false)
-- und eine neuere Nachricht ersetzt die eigene nicht
receive(string.format("Q:302:1:2:%d:618", Transports.Now()))
expectNear("eigene Periode bleibt", drifting.period, TRUE_PERIOD, 1)
-- Alte gespeicherte Daten (ganze Sekunden, ohne periodError)
drifting.periodError, drifting.period = nil, 310
drifting.syncAt = Transports.Now() - 60
expect("alte Periode zeigt kurz danach genau", select(2, Transports.SecondsToDeparture(drifting)), false)
drifting.syncAt = Transports.Now() - 2 * 86400
expect("alte Periode nach 2 Tagen unbekannt", Transports.SecondsToDeparture(drifting), nil)
expect("keine Fehler", #wow.errors, 0)
