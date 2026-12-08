-- Eroberungsbalken auf der Karte (Einstellung bgMapTimers, Standard an): neben jedem umkämpften Ziel der Weltkarte und
-- der Schlachtfeldkarte (Blizzard_BattlefieldMap, falls geladen) ein Balken aus UI/CaptureBar.lua (Wappen, Zeit). Eigene Rahmen am
-- Kartenbild (map:GetCanvas()), positioniert über die normierte Position des Kartenpunkts (Points().position); kein
-- Eingriff in Blizzards Kartenfunktionen (Taint). Nur im Schlachtfeld, nur für die Karte, die gerade angezeigt wird
-- und zum Schlachtfeld gehört (map:GetMapID()); Takt ns.Every, ein Durchlauf ohne offene Karte kostet fast nichts.
local _, ns = ...
local Status = ns.BattlegroundStatus

local BattlegroundMapTimers = {}
ns.BattlegroundMapTimers = BattlegroundMapTimers

local UPDATE_SECONDS = 1
local BAR_HEIGHT = 14  -- klein: nur Wappen und Zeit, der Kartenpunkt daneben nennt das Ziel
local OFFSET_X = 14  -- Abstand rechts vom Kartensymbol
local MAP_FRAMES = { "WorldMapFrame", "BattlefieldMapFrame" }

ns.RegisterDefaults({ settings = { bgMapTimers = true } })

local pools = {}  -- Kartenname -> { Balken }

local function pinFor(name, canvas, index)
  pools[name] = pools[name] or {}
  local pin = pools[name][index]
  if not pin then
    pin = ns.CaptureBar.Create(canvas, { height = BAR_HEIGHT, hideName = true })
    pin:EnableMouse(false)
    pools[name][index] = pin
  end
  return pin
end

local function hideFrom(name, first)
  for index = first, #(pools[name] or {}) do pools[name][index]:Hide() end
end

-- Balken auf eine Karte setzen; true, wenn sie gezeigt wurde
local function drawMap(name, entries, mapID)
  local map = _G[name]
  if not (map and map.IsShown and map:IsShown() and map.GetCanvas and map.GetMapID) then return end
  local mapShown = map:GetMapID()
  if ns.IsSecret(mapShown) or mapShown ~= mapID then return end
  local canvas = map:GetCanvas()
  local width, height = canvas:GetWidth(), canvas:GetHeight()
  if not (width and height) then return end
  local shown = 0
  for _, entry in ipairs(entries) do
    shown = shown + 1
    local pin = pinFor(name, canvas, shown)
    pin:SetEntry(entry)
    -- über Kartenbild und Kartensymbolen (sonst Ebene der Kartenkacheln)
    local levels = map.GetPinFrameLevelsManager and map:GetPinFrameLevelsManager()
    pin:SetFrameLevel(levels and levels:GetValidFrameLevel("PIN_FRAME_LEVEL_AREA_POI") + 1
      or canvas:GetFrameLevel() + 1)
    local scale = 1 / ((map.GetCanvasScale and map:GetCanvasScale()) or 1)  -- feste Größe auf dem Bildschirm
    pin:SetScale(scale)
    pin:ClearAllPoints()
    -- Versatz gilt in der Skalierung des Balkens: durch scale teilen (wie Blizzard_MapCanvas AcquirePin)
    pin:SetPoint("LEFT", canvas, "TOPLEFT", (entry.position.x * width) / scale + OFFSET_X,
      -(entry.position.y * height) / scale)
    pin:Show()
  end
  hideFrom(name, shown + 1)
  return true
end

local function refresh()
  local entries, mapID = {}, nil
  if ns.db and ns.BattlegroundSettings.Get("bgMapTimers") then
    mapID = Status.MapID()
    for _, entry in ipairs(mapID and Status.Objectives() or {}) do
      if entry.position then table.insert(entries, entry) end
    end
  end
  for _, name in ipairs(MAP_FRAMES) do
    if not (mapID and drawMap(name, entries, mapID)) then hideFrom(name, 1) end
  end
end

-- Sichtbare Balken je Karte (Tests): { { text, colorName, x, y } }
function BattlegroundMapTimers.Pins(name)
  local list = {}
  for _, pin in ipairs(pools[name] or {}) do
    if pin:IsShown() then
      local point = pin._points[#pin._points]
      table.insert(list, { text = pin:GetText(), colorName = pin.colorName, x = point[4], y = point[5] })
    end
  end
  return list
end

ns.Every(UPDATE_SECONDS, refresh, function() return ns.BattlegroundSettings.Get("bgMapTimers") == true end)
ns.RegisterApply(refresh)
