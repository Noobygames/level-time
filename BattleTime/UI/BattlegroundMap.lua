-- Eigene Schlachtfeld-Karte (LT-630, LT-599; Baustein für das Karten-Fenster UI/BattlegroundMapHud.lua und die
-- Shift+Tab-Übersicht UI/BattlegroundOverview.lua): zeichnet das Kartenbild des Schlachtfelds und darauf
--   * die Ziele (BattlegroundStatus.Points(), normierte Kartenposition aus der Kartenpunkt-Schnittstelle, keine eigenen
--     Koordinatentabellen): Kartensymbol des Spiels, Rand in der Farbe des Besitzers (Allianz blau, Horde rot; umkämpft:
--     Angreifer) und bei laufender Eroberung die Restzeit darunter. Blinkt, solange der Alarm läuft (BattlegroundAlarm)
--   * die Flaggen (Warsongschlucht, Darkspear Islands): GetNumBattlefieldFlagPositions und
--     C_PvP.GetBattlefieldFlagPosition(Index, Karte) wie Blizzards BattlefieldFlagDataProvider; gezeichnet wird die
--     Textur, die das Spiel mitliefert (zeigt die Flagge der Fraktion). Position nil = Flagge am Stand, nichts zu zeichnen.
-- Kartenbild wie Fojji (FojjiCore_Battlegrounds/Chart.lua:73-79 und 148-170): C_Map.GetMapArtLayers(Karte)[1] liefert
-- Ebenen- und Kachelgröße, C_Map.GetMapArtLayerTextures(Karte, 1) die Kacheln zeilenweise; Kacheln über den Rand
-- werden vom Rahmen abgeschnitten (SetClipsChildren). Ohne Kartenbild bleibt der dunkle Grund.
-- Geheime Werte (Forever): alle Zahlen werden vor der Nutzung auf Lesbarkeit geprüft; Positionen, die geheim sind,
-- werden nicht gezeichnet. Ungeprüft im Spiel: ob Forever die Flaggenpositionen im Kampf preisgibt (Prüfung LT599.bg.flag).
local _, ns = ...
if ns.INERT then return end
local Status = ns.BattlegroundStatus
local Theme = ns.Theme

local BattlegroundMap = {}
ns.BattlegroundMap = BattlegroundMap

local DEFAULT_LAYER = { width = 1002, height = 668, tileWidth = 256, tileHeight = 256 }  -- wie Fojji bei fehlender Angabe
local PIN_SIZE = 16
local BORDER = 2
local FLAG_SIZE = 20
local MAX_FLAGS = 4
local FACTION_COLOR = { Alliance = "info", Horde = "bad" }
local FLASH_COLOR = { 1, 0.15, 0.15, 0.7 }
local FLASH_FROM, FLASH_TO, FLASH_SECONDS = 0.9, 0.15, 0.4

local function number(value)
  if ns.IsSecret(value) or type(value) ~= "number" then return nil end
  return value
end

local function layerOf(mapID)
  local layers = mapID and C_Map and C_Map.GetMapArtLayers and C_Map.GetMapArtLayers(mapID)
  local layer = type(layers) == "table" and layers[1]
  if type(layer) == "table" then
    local width, height = number(layer.layerWidth), number(layer.layerHeight)
    local tileWidth, tileHeight = number(layer.tileWidth), number(layer.tileHeight)
    if width and height and tileWidth and tileHeight and width > 0 and height > 0 and tileWidth > 0 and tileHeight > 0 then
      return { width = width, height = height, tileWidth = tileWidth, tileHeight = tileHeight }
    end
  end
  return DEFAULT_LAYER
end

-- Kartenbild legen; nur bei neuer Karte oder Breite (Signatur)
local function layout(map, mapID)
  local signature = tostring(mapID) .. ":" .. map.width
  if map.laid == signature then return end
  map.laid = signature
  local layer = layerOf(mapID)
  local width = map.width
  local height = math.floor(width * layer.height / layer.width + 0.5)
  map:SetSize(width, height)
  map.height = height
  for _, tile in ipairs(map.tiles) do tile:Hide() end
  local files = mapID and C_Map and C_Map.GetMapArtLayerTextures and C_Map.GetMapArtLayerTextures(mapID, 1)
  if type(files) ~= "table" then return end
  local columns = math.max(1, math.ceil(layer.width / layer.tileWidth))
  local tileWidth, tileHeight = layer.tileWidth / layer.width * width, layer.tileHeight / layer.height * height
  for index, file in ipairs(files) do
    local tile = map.tiles[index]
    if not tile then
      tile = map.canvas:CreateTexture(nil, "ARTWORK")
      map.tiles[index] = tile
    end
    tile:SetTexture(file)
    tile:ClearAllPoints()
    tile:SetPoint("TOPLEFT", map.canvas, "TOPLEFT", ((index - 1) % columns) * tileWidth, -math.floor((index - 1) / columns) * tileHeight)
    tile:SetSize(tileWidth + 0.4, tileHeight + 0.4)  -- kleine Überlappung gegen Nähte
    tile:Show()
  end
end

local function newPin(map)
  local pin = CreateFrame("Frame", nil, map.over)
  pin:SetSize(PIN_SIZE, PIN_SIZE)
  pin:EnableMouse(true)
  pin.flash = pin:CreateTexture(nil, "BACKGROUND")
  pin.flash:SetPoint("CENTER")
  pin.flash:SetSize(PIN_SIZE * 2, PIN_SIZE * 2)
  pin.flash:SetColorTexture(unpack(FLASH_COLOR))
  pin.blink = pin.flash:CreateAnimationGroup()
  local fade = pin.blink:CreateAnimation("Alpha")
  if fade.SetFromAlpha and fade.SetToAlpha then
    fade:SetFromAlpha(FLASH_FROM)
    fade:SetToAlpha(FLASH_TO)
    fade:SetDuration(FLASH_SECONDS)
  end
  pin.blink:SetLooping("BOUNCE")
  pin.border = pin:CreateTexture(nil, "BORDER")
  pin.border:SetAllPoints()
  pin.icon = pin:CreateTexture(nil, "ARTWORK")
  pin.icon:SetPoint("TOPLEFT", pin, "TOPLEFT", BORDER, -BORDER)
  pin.icon:SetPoint("BOTTOMRIGHT", pin, "BOTTOMRIGHT", -BORDER, BORDER)
  pin.time = pin:CreateFontString(nil, "OVERLAY", Theme.Font("body", true))
  pin.time:SetPoint("TOP", pin, "BOTTOM", 0, 0)
  pin:SetScript("OnEnter", function(self)
    if not self.pointName then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(self.pointName)
    GameTooltip:Show()
  end)
  pin:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return pin
end

local function setFlashing(pin, flashing)
  pin.flashing = flashing
  pin.flash:SetShown(flashing)
  if flashing then pin.blink:Play() else pin.blink:Stop() end
end

local function drawPin(map, index, point)
  local pin = map.pins[index] or newPin(map)
  map.pins[index] = pin
  local owner = Status.Holder(point) or point.attacker
  -- Rand und Symbol nur bei Änderung setzen (je Pin und Sekunde)
  local color = FACTION_COLOR[owner] or "muted"
  if pin.color ~= color then
    pin.color = color
    pin.border:SetColorTexture(Theme.RGB(color))
  end
  local atlas = point.atlasName or false
  if pin.atlas ~= atlas then
    pin.atlas = atlas
    if atlas then pin.icon:SetAtlas(atlas) else pin.icon:SetColorTexture(Theme.RGB("accent")) end
  end
  ns.Widgets.SetTextIfChanged(pin.time, point.seconds and ns.BattlegroundDisplay.TimeText(point) or "")
  pin.pointName = point.name
  -- Position selbst merken: echte Frames geben gesetzte Anker nicht als Feld zurück (Shown, Prüfungen)
  pin.x, pin.y = point.position.x * map.width, -point.position.y * map.height
  pin:ClearAllPoints()
  pin:SetPoint("CENTER", map.over, "TOPLEFT", pin.x, pin.y)
  setFlashing(pin, ns.BattlegroundAlarm ~= nil and ns.BattlegroundAlarm.Flashing(point.name))
  pin:Show()
end

local function drawFlags(map, mapID)
  local used = 0
  local count = number(mapID and GetNumBattlefieldFlagPositions and GetNumBattlefieldFlagPositions())
  if count and C_PvP and C_PvP.GetBattlefieldFlagPosition then
    for index = 1, math.min(count, MAX_FLAGS) do
      local x, y, texture = C_PvP.GetBattlefieldFlagPosition(index, mapID)
      x, y = number(x), number(y)
      if x and y and (x ~= 0 or y ~= 0) then
        used = used + 1
        local flag = map.flags[used]
        if not flag then
          flag = map.over:CreateTexture(nil, "OVERLAY")
          flag:SetSize(FLAG_SIZE, FLAG_SIZE)
          map.flags[used] = flag
        end
        if texture ~= nil and not ns.IsSecret(texture) then flag:SetTexture(texture) end
        flag.x, flag.y = x * map.width, -y * map.height
        flag:ClearAllPoints()
        flag:SetPoint("CENTER", map.over, "TOPLEFT", flag.x, flag.y)
        flag:Show()
      end
    end
  end
  for index = used + 1, #map.flags do map.flags[index]:Hide() end
end

local function refresh(map)
  local mapID = Status.MapID()
  layout(map, mapID)
  local used = 0
  for _, point in ipairs(Status.Points()) do
    if point.position then
      used = used + 1
      drawPin(map, used, point)
    end
  end
  for index = used + 1, #map.pins do map.pins[index]:Hide() end
  drawFlags(map, mapID)
end

-- Karte der Breite width in parent anlegen (Höhe folgt dem Seitenverhältnis des Kartenbilds); map:Refresh() zeichnet neu
function BattlegroundMap.Create(parent, width)
  local map = CreateFrame("Frame", nil, parent)
  map.width, map.height = width, math.floor(width * DEFAULT_LAYER.height / DEFAULT_LAYER.width + 0.5)
  map:SetSize(map.width, map.height)
  if map.SetClipsChildren then map:SetClipsChildren(true) end
  map.background = map:CreateTexture(nil, "BACKGROUND")
  map.background:SetAllPoints()
  map.background:SetColorTexture(Theme.RGB("surface"))
  map.canvas = CreateFrame("Frame", nil, map)
  map.canvas:SetAllPoints()
  map.over = CreateFrame("Frame", nil, map)
  map.over:SetAllPoints()
  map.over:SetFrameLevel(map:GetFrameLevel() + 4)
  map.tiles, map.pins, map.flags = {}, {}, {}
  function map:Refresh() refresh(self) end
  return map
end

-- Gezeichnete Ziele und Flaggen (Tests, Prüfungen): { pins = { { name, x, y, flashing, time } }, flags = { { x, y } } }
function BattlegroundMap.Shown(map)
  local result = { pins = {}, flags = {} }
  for _, pin in ipairs(map.pins) do
    if pin:IsShown() then
      table.insert(result.pins, { name = pin.pointName, x = pin.x, y = pin.y, flashing = pin.flashing == true,
        time = pin.time:GetText() })
    end
  end
  for _, flag in ipairs(map.flags) do
    if flag:IsShown() then
      table.insert(result.flags, { x = flag.x, y = flag.y })
    end
  end
  return result
end
