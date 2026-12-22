-- Anzeigen der Schiffs- und Zeppelin-Zeiten (Assist/TransportTimes.lua, Roadmap 440):
--   Minimap   Symbole mit Countdown je Anleger: UI/TransportMinimap.lua
--   Plakette  über der Namensplakette des Transportmeisters je Strecke "Tirisfal Glades: Abfahrt in 1m 23s" (NPC-ID in
--             dock.npcIds; bekannte Zeppelinmeister und Meister mit Titel ordnet Transports.DockOfMaster selbst zu,
--             sonst /lt transport master).
--             Befreundete NPC-Namensplaketten müssen im Spiel eingeschaltet sein; die CVar ändern wir nicht.
--   Tooltip   eine Zeile im Tooltip des Transportmeisters (Post-Call wie Assist/Tooltip.lua, kein Taint); ein Meister
--             mit Titel ohne gelernte Zeiten bekommt den Hinweis, die Strecke einmal zu fahren
-- Anleger werden über ihren Schlüssel "Pfad:Halt" angesprochen (Assist/TransportTimes.lua).
-- Aktualisierung im Ein-Sekunden-Takt (ns.Every), Texte nur bei Änderung gesetzt.
local _, ns = ...
local L = ns.L
local Transports = ns.Transports

local TransportDisplay = {}
ns.TransportDisplay = TransportDisplay

local UPDATE_SECONDS = 1
local PLATE_WIDTH = 260
local PLATE_OFFSET = 6

local plates = {}  -- Einheit -> { frame, text }

-- Wie die Flugzeit (UI/FlightDisplay.lua): "1m 23s" statt "1:23"
-- Ungefähre Zeiten mit "~" (auch Minimap)
function TransportDisplay.Clock(seconds, approximate)
  local text = ns.Format.Duration(math.max(0, math.floor(seconds + 0.5)))
  return approximate and "~" .. text or text
end

-- Kurzer Name für die Plakette: wohin es geht (Abfahrt) bzw. woher es kommt (Ankunft); der Zielname unterscheidet
-- auch zwei Strecken ab Anlegern gleichen Zonennamens
local function shortName(route, kind)
  return Transports.DockName(Transports.StopKey(route.path, kind == "arrives" and route.from or route.to))
end

-- Kurzform ("Nach Tirisfal: 1m 23s") oder volle Strecke ("Durotar > Tirisfal: Abfahrt in 1m 23s")
local FORMATS = {
  short = { departs = "TRANSPORT_TO", arrives = "TRANSPORT_FROM" },
  full = { departs = "TRANSPORT_DEPARTS", arrives = "TRANSPORT_ARRIVES" },
}
local function lineText(name, line, short)
  local key = FORMATS[short and "short" or "full"][line.kind]
  if key then return string.format(L[key], name, TransportDisplay.Clock(line.seconds, line.approximate)) end
  return string.format(L.TRANSPORT_UNKNOWN, name)
end

-- Textzeilen für einen Anleger (Schlüssel "Pfad:Halt"; Liste von Strings); short = nur Ziel bzw. Herkunft statt
-- "Von > Nach"
function TransportDisplay.TextsFor(dockKey, short)
  local texts = {}
  for _, line in ipairs(Transports.LinesFor(dockKey)) do
    local name = short and shortName(line.route, line.kind) or Transports.RouteName(line.route)
    table.insert(texts, lineText(name, line, short))
  end
  return texts
end

-- Eigene Plaketten (Media/Transport/<Art><Größe>.tga, Quelle tools/sprites/transport) in mehreren Größen: UI-Texturen
-- haben keine Mipmaps, ein großes Bild stark verkleinert flimmert. Gewählt wird die kleinste Größe, die die
-- tatsächliche Pixelgröße auf dem Bildschirm abdeckt.
local ICON_FOLDER = "Interface\\AddOns\\LevelTimer\\Media\\Transport\\"
local ICON_NAMES = { zeppelin = "Zeppelin", boat = "Ship" }
local ICON_SIZES = { 32, 64, 128, 256 }
local UI_HEIGHT = 768              -- Höhe des UI-Koordinatensystems bei Skalierung 1
local FALLBACK_SCREEN_HEIGHT = 1080 -- ohne GetPhysicalScreenSize (Era)

local function screenPixelsPerUnit()
  local height
  if GetPhysicalScreenSize then height = select(2, GetPhysicalScreenSize()) end
  return (type(height) == "number" and height > 0 and height or FALLBACK_SCREEN_HEIGHT) / UI_HEIGHT
end

-- Textur für das Symbol eines Anlegers, size in Einheiten von frame (dessen effektive Skalierung zählt mit)
function TransportDisplay.Icon(dockKey, frame, size)
  local name = ICON_NAMES[ns.TransportPaths.Kind(Transports.PathOf(dockKey))]
  local pixels = size * frame:GetEffectiveScale() * screenPixelsPerUnit()
  local chosen = ICON_SIZES[#ICON_SIZES]
  for _, candidate in ipairs(ICON_SIZES) do
    if candidate >= pixels then chosen = candidate break end
  end
  return ICON_FOLDER .. name .. chosen
end

-- Anleger dicht beieinander (die zwei Zeppelintürme in Tirisfal) zu einem Symbol zusammenfassen, sonst liegen zwei
-- Symbole übereinander und nur eines ist erreichbar. Jeder Punkt der Ergebnisliste bekommt dockKeys (sortiert);
-- keyField/xField/yField benennen Schlüssel und Koordinaten, distanceX/distanceY gelten je Achse in deren Einheit.
-- Türme eines Orts liegen laut Spieldaten bis rund 60 Yards auseinander (Tirisfal 58, Grom'gol 57, Durotar 51).
TransportDisplay.MERGE_YARDS = 120
function TransportDisplay.Merge(points, keyField, xField, yField, distanceX, distanceY)
  local merged = {}
  for _, point in ipairs(points) do
    local into
    for _, other in ipairs(merged) do
      if math.abs(other[xField] - point[xField]) <= distanceX and math.abs(other[yField] - point[yField]) <= distanceY then
        into = other
        break
      end
    end
    if into then
      table.insert(into.dockKeys, point[keyField])
      table.sort(into.dockKeys)
    else
      point.dockKeys = { point[keyField] }
      table.insert(merged, point)
    end
  end
  return merged
end

-- Ziel eines Anlegers: Namen der übrigen gelernten Halte seines Pfads ("Orgrimmar"; mehrere mit " / "), nil = keiner
function TransportDisplay.DestinationName(dockKey)
  local path = Transports.PathOf(dockKey)
  local names = {}
  local stops = ns.TransportPaths.Stops(path)
  for index = 1, stops and #stops or 2 do  -- ohne Spieldaten: zwei Halte je Pfad
    local key = Transports.StopKey(path, index)
    local name = key ~= dockKey and Transports.DockName(key)
    if name and name ~= "?" then table.insert(names, name) end
  end
  return #names > 0 and table.concat(names, " / ") or nil
end

-- Sekunden bis zur nächsten bekannten Abfahrt an den Anlegern (Liste von Schlüsseln) und ob ungefähr, oder nil
function TransportDisplay.NextDeparture(dockKeys)
  local soonest, approximate
  for _, dockKey in ipairs(dockKeys) do
    for _, line in ipairs(Transports.LinesFor(dockKey)) do
      if line.kind == "departs" and (not soonest or line.seconds < soonest) then
        soonest, approximate = line.seconds, line.approximate
      end
    end
  end
  return soonest, approximate
end

-- Tooltip eines Anleger-Symbols (Minimap-Rand, Weltkarte; dockKeys = zusammengefasste Anleger): Name, darunter je
-- Strecke aller Anleger die Kurzform
function TransportDisplay.ShowTooltip(owner, dockKeys)
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  GameTooltip:AddLine(Transports.DockName(dockKeys[1]))
  local texts = {}
  for _, dockKey in ipairs(dockKeys) do
    for _, text in ipairs(TransportDisplay.TextsFor(dockKey, true)) do table.insert(texts, text) end
  end
  if #texts == 0 then texts = { L.TRANSPORT_MASTER_UNLEARNED } end
  for _, text in ipairs(texts) do GameTooltip:AddLine(text, ns.Theme.RGB("info")) end
  GameTooltip:Show()
end

local function active()
  return Transports.IsEnabled()
end

---------------------------------------------------------------------------
-- Namensplakette des Transportmeisters
---------------------------------------------------------------------------
local function plateOf(unit)
  return C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit(unit)
end

local function dockOfUnit(unit)
  local guid = UnitGUID(unit)
  local npcId = Transports.NpcId(guid)
  return npcId and Transports.DockOfMaster(npcId, unit)
end

local function hidePlate(unit)
  local entry = plates[unit]
  if entry then entry.frame:Hide() end
end

local function showPlate(unit)
  hidePlate(unit)
  if not (active() and ns.db.transportNameplate) then return end
  local dockName = dockOfUnit(unit)
  if not dockName then return end
  local plate = plateOf(unit)
  if not plate then return end
  local texts = TransportDisplay.TextsFor(dockName, true)
  if #texts == 0 then return end
  local entry = plates[unit]
  if not entry then
    local holder = CreateFrame("Frame", nil, plate)
    holder:SetSize(PLATE_WIDTH, 14)
    entry = { frame = holder, text = holder:CreateFontString(nil, "OVERLAY", ns.Theme.Font("small", true)) }
    entry.text:SetPoint("BOTTOM", holder, "BOTTOM", 0, 0)
    plates[unit] = entry
  end
  entry.frame:SetParent(plate)
  entry.frame:ClearAllPoints()
  entry.frame:SetPoint("BOTTOM", plate, "TOP", 0, PLATE_OFFSET)
  entry.text.unit = unit
  ns.Widgets.SetTextIfChanged(entry.text, table.concat(texts, "\n"))
  entry.frame:Show()
end

local function refreshPlates()
  if not (active() and ns.db.transportNameplate) then
    for unit in pairs(plates) do hidePlate(unit) end
    return
  end
  if not (Transports.HasMasters() or Transports.NearestDock(Transports.PlayerPosition())) then return end
  for unit in pairs(ns.NamePlates.Active()) do
    local exists = UnitExists(unit)
    if not ns.IsSecret(exists) and exists then showPlate(unit) end
  end
end

-- Text über der Plakette dieser Einheit (nil = keiner), für Tests
function TransportDisplay.PlateText(unit)
  local entry = plates[unit]
  if not (entry and entry.frame:IsShown()) then return nil end
  return entry.text._text or (entry.text.GetText and entry.text:GetText())
end

ns.RegisterEvent("NAME_PLATE_UNIT_ADDED", function(unit)
  if unit and not ns.IsSecret(unit) then showPlate(unit) end
end)
ns.RegisterEvent("NAME_PLATE_UNIT_REMOVED", function(unit)
  if unit and not ns.IsSecret(unit) then hidePlate(unit) end
end)

---------------------------------------------------------------------------
-- Tooltip
---------------------------------------------------------------------------
function TransportDisplay.TooltipLines(unit)
  if not (active() and ns.db.transportTooltip) then return nil end
  local dockName = dockOfUnit(unit)
  local texts = dockName and TransportDisplay.TextsFor(dockName) or {}
  if #texts > 0 then return texts end
  if Transports.IsMasterTitle(Transports.UnitTitle(unit)) then return { L.TRANSPORT_MASTER_UNLEARNED } end
  return nil
end

local function onUnitTooltip(tooltip)
  if type(tooltip) ~= "table" or type(tooltip.GetUnit) ~= "function" then return end
  local _, unit = tooltip:GetUnit()
  if ns.IsSecret(unit) or type(unit) ~= "string" then return end
  local lines = TransportDisplay.TooltipLines(unit)
  if not lines then return end
  for _, line in ipairs(lines) do tooltip:AddLine(line, ns.Theme.RGB("info")) end
end

local hooked = false
local function hookTooltip()
  if hooked or not GameTooltip then return end
  hooked = true
  local unitType = Enum and Enum.TooltipDataType and Enum.TooltipDataType.Unit
  if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and unitType then
    TooltipDataProcessor.AddTooltipPostCall(unitType, onUnitTooltip)
  else
    GameTooltip:HookScript("OnTooltipSetUnit", function(self)
      onUnitTooltip(self)
      self:Show()  -- Größe nach der neuen Zeile anpassen
    end)
  end
end

---------------------------------------------------------------------------
-- Anbindung
---------------------------------------------------------------------------
ns.Every(UPDATE_SECONDS, refreshPlates, Transports.IsEnabled)

ns.RegisterApply(function()
  if not active() then
    for unit in pairs(plates) do hidePlate(unit) end
  end
end)
ns.OnLogin(hookTooltip)
