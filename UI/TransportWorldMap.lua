-- Schiffe und Zeppeline auf der Weltkarte (Einstellung transportWorldMap, Roadmap 459, nicht in Retail): an jedem
-- gelernten Anleger ein Zeppelin- bzw. Schiffssymbol (dieselben wie am Minimap-Rand, UI/TransportMinimap.lua); der
-- Tooltip nennt je Strecke "Nach Tirisfal: 1m 23s" (UI/TransportDisplay.lua) und zählt beim Überfahren mit.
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
  -- Abstand in Yards als Anteil dieser Karte (x = West-Ost-Breite, y = Nord-Süd-Höhe)
  local width, height = ns.MapCoords.Size(mapID)
  local yards = ns.TransportDisplay.MERGE_YARDS
  return ns.TransportDisplay.Merge(points, "dockKey", "x", "y", yards / (width or FALLBACK_MAP_YARDS),
    yards / (height or FALLBACK_MAP_YARDS))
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
  if GameTooltip:IsOwned(hovered.pin) then ns.TransportDisplay.ShowTooltip(hovered.pin, hovered.dockKeys)
  else hovered = nil end
end, function() return hovered ~= nil end)

local function apply(db)
  layer.SetEnabled(Transports.IsAvailable() and db.transportTimers and db.transportWorldMap)
end
ns.OnLogin(function() apply(ns.db) end)
ns.RegisterApply(apply)
