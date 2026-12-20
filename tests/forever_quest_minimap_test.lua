-- (wow.advance vor jedem Bild: der Pin-Cache liest die Position je GetTime nur einmal)
-- Gelernte Questorte auf der Minimap (LT-258): Zielorte offener und Abgabe-NPC fertiger Quests, über die Zonengrenze
-- (Spieler in Elwynn, Abgabe in Sturmwind), am Rand blass, Einstellungen questMap/questMinimap.
-- Nur eigene Symbole (mit point) zählen; Dungeonquest-Geber teilen die Minimap.
local player = { 0.5, 0.5 }
C_Map = {
  GetBestMapForUnit = function() return 1429 end,
  GetPlayerMapPosition = function(mapID)
    if mapID ~= 1429 or not player then return nil end
    return { GetXY = function() return player[1], player[2] end }
  end,
}

local pins = {}
local realCreate = CreateFrame
CreateFrame = function(kind, name, parent)
  local frame = realCreate(kind, name, parent)
  if parent == Minimap then table.insert(pins, frame) end
  return frame
end
local function shown()
  local list = {}
  for _, pin in ipairs(pins) do
    if pin:IsShown() and type(rawget(pin, "point")) == "table" then table.insert(list, pin) end
  end
  return list
end
local function offset(pin)
  local point = pin._points[#pin._points]
  return point[4], point[5]
end

wow.state.questLog = { { questID = 60, title = "Eberjagd", objectives = { { text = "Eber: 1/5", finished = false } } } }
wow.login({ level = 10 })
expect("Standard: an, folgt der Weltkarte", addon.db.questMinimap, true)
expect("Weltkarte aus: Minimap aus", addon.db.questMap, false)

-- Abgabe in Sturmwind, umgerechnet genau am Spieler in Elwynn; ein Zielort direkt am Spieler
local turnX, turnY = 0.5, 0.5
local stormX, stormY = addon.MapCoords.Translate(1429, turnX, turnY, 1453)
expectTrue("Sturmwind umrechenbar", stormX ~= nil)
LevelTimerStatsDB.questNpcs = { [60] = {
  turnIn = { name = "Gryan", mapID = 1453, x = stormX, y = stormY },
  spots = { { mapID = 1429, x = 0.5, y = 0.5 } },
} }
wow.fire("QUEST_LOG_UPDATE")
wow.advance(0.3) wow.update(0.3)
expect("Weltkarte aus: keine Symbole", #shown(), 0)

addon.Set("questMap", true)
wow.advance(0.3) wow.update(0.3)
local list = shown()
expect("offene Quest: ein Zielort", #list, 1)
expect("Zielort-Tooltipdaten", list[1].point.questID, 60)
local x, y = offset(list[1])
expectTrue("Zielort in der Mitte", math.abs(x) < 0.01 and math.abs(y) < 0.01)

-- Fertig: Fragezeichen am Abgabe-NPC jenseits der Zonengrenze
wow.state.questLog[1].isComplete = 1
wow.fire("QUEST_LOG_UPDATE")
wow.advance(0.3) wow.update(0.3)
list = shown()
expect("fertig: nur die Abgabe", #list, 1)
expect("Abgabe-NPC", list[1].point.npc, "Gryan")
x, y = offset(list[1])
expectTrue("Abgabe über die Zonengrenze in der Mitte", math.abs(x) < 0.01 and math.abs(y) < 0.01)

-- Etwas außerhalb des Sichtradius: blass am Rand
local radius = addon.MinimapPins.Radius()
local _, northCenter = addon.MapCoords.MapToWorld(1429, 0.5, 0.5)
local _, northFurther = addon.MapCoords.MapToWorld(1429, 0.5, 0.6)
local yardsPerUnit = math.abs(northFurther - northCenter) / 0.1
player = { 0.5, 0.5 + radius * 1.5 / yardsPerUnit }
wow.advance(0.3) wow.update(0.3)
list = shown()
expect("am Rand gezeigt", #list, 1)
expectNear("am Rand blass", list[1]:GetAlpha(), 0.6)
x, y = offset(list[1])
expectTrue("am Rand oben (nach Norden)", y > 0 and math.abs(x) < 0.01)

-- Leistung: stehender Spieler fasst die Pins nicht an; ein neuer Questlog-Stand liest den Questlog einmal (nicht je
-- Karte) und rechnet keine Kartenpunkte neu in Weltkoordinaten um
local edgePin = list[1]
local moves = { count = 0 }
local setPoint = edgePin.SetPoint
edgePin.SetPoint = function(...) moves.count = moves.count + 1 return setPoint(...) end
for _ = 1, 10 do wow.advance(0.3) wow.update(0.3) end
expect("stehend: keine Neuplatzierung", moves.count, 0)
local conversions = { count = 0 }
local mapToWorld = addon.MapCoords.MapToWorld
addon.MapCoords.MapToWorld = function(mapID, ...)
  if mapID == 1453 then conversions.count = conversions.count + 1 end  -- Abgabe in Sturmwind, nicht der Spieler
  return mapToWorld(mapID, ...)
end
wow.fire("QUEST_LOG_UPDATE")
wow.advance(0.3) wow.update(0.3)
expect("Kartenpunkte aus dem Speicher", conversions.count, 0)
expect("neuer Stand: neu gezeichnet", moves.count, 1)
addon.MapCoords.MapToWorld = mapToWorld
-- Weltkarte und Minimap lesen den Questlog einmal je Stand, nicht je Karte
local scans = { count = 0 }
local entries = addon.QuestLog.Entries
addon.QuestLog.Entries = function() scans.count = scans.count + 1 return entries() end
wow.fire("QUEST_LOG_UPDATE")
addon.QuestMap.MapIDs()
addon.QuestMap.PointsOn(1429)
addon.QuestMap.PointsOn(1453)
expect("ein Questlog-Durchlauf je Stand", scans.count, 1)
addon.QuestLog.Entries = entries

-- Laufen (LT-809): gleicher Kandidat wird nur verschoben, nicht neu bemalt (Atlas-Abfrage und Texturen je Frame)
local paints = { count = 0 }
local paint = addon.MapPins.Paint
addon.MapPins.Paint = function(...) paints.count = paints.count + 1 return paint(...) end
wow.advance(0.3) wow.update(0.3)  -- neuer Questlog-Stand von oben: einmal neu bemalt
paints.count, moves.count = 0, 0
for step = 1, 5 do
  player = { 0.5, player[2] - step * 0.0001 }
  wow.advance(0.3) wow.update(0.3)
end
expect("laufen: jedes Bild verschoben", moves.count, 5)
expect("laufen: nicht neu bemalt", paints.count, 0)
addon.Set("questMinimap", false)
addon.Set("questMinimap", true)
wow.advance(0.3) wow.update(0.3)
expect("Einstellung geändert: neu bemalt", paints.count, 1)
addon.MapPins.Paint = paint

-- Minimap-Schalter aus: Symbole weg
addon.Set("questMinimap", false)
expect("Minimap aus: keine Symbole", #shown(), 0)
expect("Fehler?", #wow.errors, 0)
