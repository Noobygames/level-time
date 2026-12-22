-- Schiffs- und Zeppelin-Anleger auf der Minimap (Einstellung transportMinimap, nicht in Retail): ein Symbol mit dem
-- Countdown der nächsten bekannten Abfahrt darunter ("?" ohne bekannte Zeit) für jeden gelernten Anleger des Kontinents
-- und für alle Halte der Pfade, deren Zeit bekannt ist (auch ohne eigene Fahrt, z.B. aus geteilten Zeiten). Weit
-- entfernte Anleger stehen am Minimaprand in Richtung des Anlegers (ganzer Kontinent). Der Tooltip nennt den Anleger und
-- alle Strecken (Texte aus UI/TransportDisplay.lua). Platzierung und Takt: Lib/MinimapPins.lua, der Countdown läuft im
-- Ein-Sekunden-Takt (Pins werden nur bei Bewegung neu platziert). Anleger heißen hier nach ihrem Schlüssel "Pfad:Halt".
local _, ns = ...
local Transports = ns.Transports

local TransportMinimap = {}
ns.TransportMinimap = TransportMinimap

local PIN_SIZE = 20
local UPDATE_SECONDS = 1
local TEXT_GAP = -1
local UNKNOWN_TEXT = "?"

local pins = {}  -- alle erzeugten Pins (Countdown-Takt)

-- Karten-IDs der gelernten Anleger (ohne Doppelte) und die Anleger je Karte
local function dockMapIDs()
  local ids, seen = {}, {}
  for _, dock in pairs(Transports.Data().docks) do
    if not seen[dock.mapID] then
      seen[dock.mapID] = true
      table.insert(ids, dock.mapID)
    end
  end
  return ids
end

local function docksOn(mapID)
  local points = {}
  for key, dock in pairs(Transports.Data().docks) do
    if dock.mapID == mapID then table.insert(points, { x = dock.x, y = dock.y, dockName = key }) end
  end
  return points
end

-- Gelernte Anleger plus alle übrigen Halte der Pfade mit bekannter Abfahrt (Weltposition der Spieldaten: x = Nord,
-- y = West wie MapCoords) auf dem Kontinent instanceID
local function candidates(instanceID)
  local list = ns.MinimapPins.Collect(instanceID, dockMapIDs(), docksOn)
  local docks = Transports.Data().docks
  for path in pairs(Transports.CountdownPaths()) do
    for index, stop in ipairs(ns.TransportPaths.Stops(path)) do
      local key = Transports.StopKey(path, index)
      if stop.continent == instanceID and not docks[key] then
        table.insert(list, { north = stop.x, west = stop.y, dockName = key })
      end
    end
  end
  local yards = ns.TransportDisplay.MERGE_YARDS
  return ns.TransportDisplay.Merge(list, "dockName", "north", "west", yards, yards)
end

-- Zeit bis zur nächsten Abfahrt an den zusammengefassten Anlegern des Pins
function TransportMinimap.CountdownText(dockKeys)
  local seconds, approximate = ns.TransportDisplay.NextDeparture(dockKeys)
  if not seconds then return UNKNOWN_TEXT end
  return ns.TransportDisplay.Clock(seconds, approximate)
end

local function refreshText(pin)
  if not (pin.dockKeys and pin:IsShown()) then return end
  ns.Widgets.SetTextIfChanged(pin.text, TransportMinimap.CountdownText(pin.dockKeys))
end

local function newPin(parent, size)
  local pin = CreateFrame("Frame", nil, parent)
  pin:SetSize(size, size)
  pin.icon = pin:CreateTexture(nil, "OVERLAY")
  pin.icon:SetAllPoints()
  pin.text = pin:CreateFontString(nil, "OVERLAY", ns.Theme.Font("small", true))
  pin.text:SetPoint("TOP", pin, "BOTTOM", 0, TEXT_GAP)
  pin:SetScript("OnEnter", function(self) ns.TransportDisplay.ShowTooltip(self, self.dockKeys) end)
  pin:SetScript("OnLeave", function() GameTooltip:Hide() end)
  table.insert(pins, pin)
  return pin
end

local layer = ns.MinimapPins.Create({
  size = PIN_SIZE,
  enabled = function(db) return db.transportTimers and db.transportMinimap and Transports.IsEnabled() end,
  edge = function() return true end,
  edgeYards = math.huge,  -- ganzer Kontinent: der Randpin zeigt die Richtung zum Anleger
  edgeScale = 1,  -- am Rand volle Größe: das Symbol ist dort die einzige Anzeige der Abfahrt
  key = Transports.Revision,
  candidates = candidates,
  newPin = newPin,
  show = function(pin, candidate)
    pin.dockName, pin.dockKeys = candidate.dockKeys[1], candidate.dockKeys
    pin.icon:SetTexture(ns.TransportDisplay.Icon(candidate.dockKeys[1], Minimap, PIN_SIZE))
    refreshText(pin)
    pin:Show()
  end,
})
TransportMinimap.Update = layer.Update

ns.Every(UPDATE_SECONDS, function()
  for _, pin in ipairs(pins) do refreshText(pin) end
end, function() return Transports.IsEnabled() and ns.db.transportMinimap end)

-- Für die Prüfung LT806.transport.minimap: aktiv, Kandidaten, gezeigte Pins, Abstand zum nächsten Anleger (Yards)
function TransportMinimap.State()
  local state = layer.State()
  state.enabled = ns.db ~= nil and ns.db.transportTimers == true and ns.db.transportMinimap == true
    and Transports.IsEnabled()
  return state
end
