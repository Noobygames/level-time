-- Schiffe und Zeppeline auf der Weltkarte (Einstellung transportWorldMap, Roadmap 459, nicht in Retail): an jedem
-- gelernten Anleger ein Zeppelin- bzw. Schiffssymbol (dieselben wie am Minimap-Rand, UI/TransportMinimap.lua); der
-- Tooltip nennt je Strecke "Nach Tirisfal: 1m 23s" (UI/TransportDisplay.lua) und zählt beim Überfahren mit.
-- Türme eines Orts (Tirisfal: nach Orgrimmar und nach Grom'gol, um 60 Yards auseinander) bleiben getrennte Symbole:
-- je Turm eine Farbe und der Zielname daneben, auseinandergeschoben in Richtung ihrer echten Lage (sonst überdecken sie
-- sich). Die Minimap fasst sie weiter zusammen (UI/TransportMinimap.lua).
-- Punkte, Umrechnung anderer Zonen (Kontinent, OpenMaps zusammengesetzte Karte), Ebene und gleiche Größe bei jedem Zoom
-- übernimmt Lib/MapPins.lua.
local _, ns = ...
local Transports = ns.Transports

ns.RegisterDefaults({
  settings = {
    transportWorldMap = true,
  },
})

local TransportWorldMap = {}
ns.TransportWorldMap = TransportWorldMap

local PIN_SIZE = 28
local FALLBACK_MAP_YARDS = 5000  -- Kartengröße, wenn MapCoords sie nicht kennt
local UPDATE_SECONDS = 1
local NUDGE = PIN_SIZE / 2 + 2  -- Versatz je Turm einer Gruppe: Symbole berühren sich nicht
local TOWER_COLORS = { { 1, 0.82, 0 }, { 0.35, 0.65, 1 }, { 0.4, 0.9, 0.4 }, { 0.7, 0.45, 1 } }  -- je Turm einer Gruppe

-- Türme einer Gruppe: Farbe, Zielname und Versatz weg von der Gruppenmitte (Yards je Achse, damit die Richtung stimmt)
local function separate(group, width, height)
  local centerX, centerY = 0, 0
  for _, point in ipairs(group) do centerX, centerY = centerX + point.x / #group, centerY + point.y / #group end
  for index, point in ipairs(group) do
    local east, south = (point.x - centerX) * width, (point.y - centerY) * height
    local length = math.sqrt(east * east + south * south)
    if length == 0 then east, south, length = index * 2 - #group - 1, 0, 1 end  -- gleiche Lage: nebeneinander
    point.nudgeX, point.nudgeY = east / length * NUDGE, -south / length * NUDGE
    point.tint = TOWER_COLORS[(index - 1) % #TOWER_COLORS + 1]
    point.label = ns.TransportDisplay.DestinationName(point.dockKey)
    point.labelSide = east < 0 and "LEFT" or "RIGHT"
  end
end

-- Symbole der gelernten Anleger auf genau dieser Karte (andere Karten rechnet MapPins um)
function TransportWorldMap.PointsOn(mapID)
  local points = {}
  if not (Transports.IsEnabled() and ns.db.transportWorldMap) then return points end
  for key, dock in pairs(Transports.Data().docks) do
    if dock.mapID == mapID then
      local texture = ns.TransportDisplay.Icon(key, WorldMapFrame or UIParent, PIN_SIZE)
      table.insert(points, { x = dock.x, y = dock.y, size = PIN_SIZE, texture = texture, dockKey = key })
    end
  end
  -- Gruppen naher Türme wie auf der Minimap finden (Abstand in Yards als Anteil dieser Karte), dann je Turm ein Symbol
  local width, height = ns.MapCoords.Size(mapID)
  width, height = width or FALLBACK_MAP_YARDS, height or FALLBACK_MAP_YARDS
  local byKey = {}
  for _, point in ipairs(points) do byKey[point.dockKey] = point end
  local yards = ns.TransportDisplay.MERGE_YARDS
  local groups = ns.TransportDisplay.Merge(points, "dockKey", "x", "y", yards / width, yards / height)
  local result = {}
  for _, merged in ipairs(groups) do
    local group = {}
    for _, key in ipairs(merged.dockKeys) do
      local point = byKey[key]
      point.dockKeys = { key }
      table.insert(group, point)
      table.insert(result, point)
    end
    if #group > 1 then separate(group, width, height) end
  end
  return result
end

local function mapIDs()
  local ids, seen = {}, {}
  for _, dock in pairs(Transports.Data().docks) do
    if not seen[dock.mapID] then
      seen[dock.mapID] = true
      table.insert(ids, dock.mapID)
    end
  end
  return ids
end

local hovered  -- { pin, dockKeys } solange der Tooltip offen ist: Countdown zählt mit
local function showTooltip(pin, point)
  hovered = { pin = pin, dockKeys = point.dockKeys }
  ns.TransportDisplay.ShowTooltip(pin, point.dockKeys)
  ns.RefreshTasks()
end

local layer = ns.MapPins.Create({
  name = ns.GlobalName("TransportWorldMap"),
  label = "TransportWorldMap",
  points = TransportWorldMap.PointsOn,
  revision = function() return Transports.Revision(), ns.db and ns.db.transportWorldMap end,
  onEnter = showTooltip,
  mapIDs = mapIDs,
})

ns.Every(UPDATE_SECONDS, function()
  if hovered and GameTooltip:IsOwned(hovered.pin) then
    ns.TransportDisplay.ShowTooltip(hovered.pin, hovered.dockKeys)
  else
    hovered = nil
    ns.RefreshTasks()  -- Tooltip zu: Aufgabe ruht bis zum nächsten Überfahren
  end
end, function() return hovered ~= nil end)

local function apply(db)
  layer.SetEnabled(Transports.IsAvailable() and db.transportTimers and db.transportWorldMap)
end
ns.OnLogin(function() apply(ns.db) end)
ns.RegisterApply(apply)
