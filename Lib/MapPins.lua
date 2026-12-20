-- Punkte auf der Weltkarte (Todeskarte, Questkarte): eigener Rahmen als Kind der Kartenleinwand, eigene Texturen statt
-- Blizzards Pin-Vorlagen. Quellen (Gethe/wow-ui-source, alle vier Zweige): WorldMapFrame ist ein MapCanvas mit
-- GetMapID() und GetCanvas() (= ScrollContainer.Child, zoomt mit). Kartenwechsel kommen über einen Post-Hook auf
-- OnMapChanged (MapCanvasMixin), Größenänderungen über OnSizeChanged des eigenen Rahmens; ein gedrosseltes OnUpdate
-- des eigenen Rahmens (nur bei offener Karte) bemerkt neue Daten. Gezeichnet wird nur bei geänderter Karte oder
-- geändertem Datenstand, bei geänderter Größe nur neu verankert.
-- MapPins.Create({ name, label, points(mapID) -> { { x, y, size, color = { r, g, b, a } oder texture, atlas } },
-- revision() -> Datenstand (ein oder zwei Werte), onEnter(pin, point), onClick(pin, point, mouseButton) (optional),
-- mapIDs() -> { uiMapID, ... } (optional) }); point.alpha (optional, Standard 1) blendet einen Punkt ab; optional
-- point.tint = { r, g, b } färbt die Textur, point.label = Text neben dem Punkt (Farbe tint, Seite labelSide "LEFT"/
-- "RIGHT", sonst darunter), point.nudgeX/nudgeY = Versatz in Einheiten des Kartenfensters (rechts/oben, bei jedem Zoom gleich).
-- -> { SetEnabled(enabled), Refresh(force) }.
-- Mit mapIDs (alle Zonen mit Daten) erscheinen auch Punkte anderer Zonen, die auf der gezeigten Karte liegen (Nachbarzonen
-- am Rand einer Zonenkarte, alle Zonen auf der Kontinentkarte, OpenMaps zusammengesetzte Karte); umgerechnet über
-- Lib/MapCompat.lua. Punkte haben bei jedem Zoom dieselbe Bildschirmgröße, gemessen in Einheiten des Kartenfensters:
-- Skalierung = effektive Skalierung von WorldMapFrame / effektive Skalierung der Ebene. Das folgt jeder Skalierung der
-- Leinwand, auch der, die Kartenaddons selbst setzen (OpenMap skaliert die Leinwand in eigenen Ansichten direkt, Leatrix
-- Maps skaliert das Kartenfenster), statt Blizzards Zoomwerten (GetCanvasScale) zu vertrauen. Geprüft wird jedes Bild
-- bei offener Karte (ein Vergleich), neu verankert nur bei geänderter Skalierung; Versatz durch die Skalierung geteilt
-- wie MapCanvasPinMixin.
-- atlas hat Vorrang vor texture, wenn der Client ihn kennt (C_Texture.GetAtlasInfo); texture bleibt der Rückfall.
-- Die Weltkarte kann später geladen werden (Blizzard_WorldMap): dann hängt sich jede eingeschaltete Karte an.
local _, ns = ...

local MapPins = {}
ns.MapPins = MapPins

local CHECK_SECONDS = 0.5
local DEFAULT_SIZE = 8

local layers = {}

-- Kennt der Client den Atlas? (auch für Symbole außerhalb der Karte)
function MapPins.KnownAtlas(atlas)
  return atlas and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas) ~= nil
end
local knownAtlas = MapPins.KnownAtlas

-- Textur eines Punkts setzen: atlas, sonst texture, sonst Farbfläche color (auch für die Minimap, Lib/MinimapPins.lua)
function MapPins.Paint(texture, point)
  if knownAtlas(point.atlas) then
    texture:SetAtlas(point.atlas)
    texture:SetVertexColor(1, 1, 1, 1)
  elseif point.texture then
    texture:SetTexture(point.texture)
    texture:SetTexCoord(0, 1, 0, 1)
    local tint = point.tint
    texture:SetVertexColor(tint and tint[1] or 1, tint and tint[2] or 1, tint and tint[3] or 1, 1)
  else
    texture:SetColorTexture(unpack(point.color))
  end
end

-- Skalierung eines Rahmens auf der Leinwand, damit er in Einheiten des Kartenfensters gleich groß bleibt (auch für
-- eigene Beschriftungen, UI/TransportWorldMap.lua): effektive Skalierung von WorldMapFrame / die des Rahmens darunter
function MapPins.ScreenScale(parent)
  local map = WorldMapFrame
  if not (map and map.GetEffectiveScale and parent and parent.GetEffectiveScale) then return 1 end
  local mapScale, parentScale = map:GetEffectiveScale(), parent:GetEffectiveScale()
  if type(mapScale) ~= "number" or type(parentScale) ~= "number" or parentScale <= 0 then return 1 end
  return mapScale / parentScale
end

local function newLayer(definition)
  local layer = { definition = definition, pins = {}, enabled = false }

  local function getPin(index)
    if layer.pins[index] then return layer.pins[index] end
    local pin = CreateFrame("Frame", nil, layer.overlay)
    pin:EnableMouse(true)
    pin.texture = pin:CreateTexture(nil, "OVERLAY")
    pin.texture:SetAllPoints(pin)
    pin:SetScript("OnEnter", function(self) definition.onEnter(self, self.point) end)
    pin:SetScript("OnLeave", function() GameTooltip:Hide() end)
    if definition.onClick then
      pin:SetScript("OnMouseUp", function(self, button) ns.SafeCall(definition.onClick, self, self.point, button) end)
    end
    layer.pins[index] = pin
    return pin
  end

  -- Beschriftung neben dem Punkt (point.label), erst bei Bedarf angelegt
  local LABEL_GAP = 2
  local LABEL_ANCHORS = { LEFT = { "RIGHT", "LEFT", -LABEL_GAP, 0 }, RIGHT = { "LEFT", "RIGHT", LABEL_GAP, 0 } }
  local BELOW = { "TOP", "BOTTOM", 0, -LABEL_GAP }
  local labels = {}  -- Punkt-Rahmen -> FontString
  local function showLabel(pin, point)
    local label = labels[pin]
    if not point.label then
      if label then label:Hide() end
      return
    end
    if not label then
      label = pin:CreateFontString(nil, "OVERLAY", ns.Theme.Font("small", true))
      labels[pin] = label
    end
    local anchor = LABEL_ANCHORS[point.labelSide] or BELOW
    label:ClearAllPoints()
    label:SetPoint(anchor[1], pin, anchor[2], anchor[3], anchor[4])
    label:SetText(point.label)
    local tint = point.tint
    label:SetTextColor(tint and tint[1] or 1, tint and tint[2] or 1, tint and tint[3] or 1)
    label:Show()
  end

  -- Gezeigter Stand (Roadmap 398): Karte, Datenstand (revision() darf zwei Werte liefern) und Größe einzeln
  -- verglichen statt als zusammengesetzter Schlüssel je Prüfung; nur die Größe geändert = Punkte neu verankern
  local shown = {}
  local points = {}

  -- Punktgröße in Einheiten des Kartenfensters, unabhängig davon, wer die Leinwand skaliert
  local function pinScale()
    return MapPins.ScreenScale(layer.overlay)
  end

  local placedScale
  local function place(width, height)
    local overlay = layer.overlay
    local scale = pinScale()
    placedScale = scale
    for index, point in ipairs(points) do
      local pin = layer.pins[index]
      pin:SetScale(scale)
      pin:ClearAllPoints()
      pin:SetPoint("CENTER", overlay, "TOPLEFT", point.x * width / scale + (point.nudgeX or 0),
        -point.y * height / scale + (point.nudgeY or 0))
    end
  end

  -- Punkte der gezeigten Karte und, mit mapIDs, umgerechnete Punkte anderer Zonen im sichtbaren Bereich
  local function collect(mapID)
    if type(mapID) ~= "number" then return {} end
    local list = {}
    for _, point in ipairs(definition.points(mapID)) do table.insert(list, point) end
    if not definition.mapIDs then return list end
    local low = -ns.MapCompat.VisibleMargin()
    local high = 1 - low
    for _, sourceID in ipairs(definition.mapIDs()) do
      if sourceID ~= mapID then
        for _, point in ipairs(definition.points(sourceID)) do
          local x, y = ns.MapCompat.Translate(sourceID, point.x, point.y, mapID)
          if x and y and x >= low and x <= high and y >= low and y <= high then
            table.insert(list, setmetatable({ x = x, y = y }, { __index = point }))
          end
        end
      end
    end
    return list
  end

  -- Über OpenMaps Kartenkunst heben; Rahmenebenen auf der Karte nicht im Kampf ändern (wie OpenMap selbst)
  local function updateLevel()
    local overlay = layer.overlay
    local level = ns.MapCompat.OverlayLevel(WorldMapFrame:GetCanvas())
    if overlay:GetFrameLevel() ~= level and not InCombatLockdown() then overlay:SetFrameLevel(level) end
  end

  function layer.Refresh(force)
    local overlay, map = layer.overlay, WorldMapFrame
    if not overlay or not map.GetMapID then return end
    local mapID = map:GetMapID()
    local width, height = overlay:GetWidth(), overlay:GetHeight()
    local revision, subRevision = definition.revision()
    local stitched = ns.MapCompat.Stitched()
    local sameData = not force and shown.valid and shown.mapID == mapID and shown.revision == revision
      and shown.subRevision == subRevision and shown.stitched == stitched
    if sameData and shown.width == width and shown.height == height then return end
    shown.valid, shown.mapID, shown.revision, shown.subRevision = true, mapID, revision, subRevision
    shown.width, shown.height, shown.stitched = width, height, stitched
    updateLevel()
    if sameData then return place(width, height) end
    points = collect(mapID)
    for index, point in ipairs(points) do
      local pin = getPin(index)
      pin.point = point
      local size = point.size or DEFAULT_SIZE
      pin:SetSize(size, size)
      pin:SetAlpha(point.alpha or 1)
      MapPins.Paint(pin.texture, point)
      showLabel(pin, point)
      pin:Show()
    end
    place(width, height)
    for index = #points + 1, #layer.pins do layer.pins[index]:Hide() end
  end

  function layer.Forget()
    shown.valid = false
  end

  local function attach()
    local map = WorldMapFrame
    if layer.overlay or type(map) ~= "table" or not map.GetCanvas then return end
    local canvas = map:GetCanvas()
    if not canvas then return end
    local overlay = CreateFrame("Frame", definition.name, canvas)
    overlay:SetAllPoints(canvas)
    overlay:SetFrameLevel(ns.MapCompat.OverlayLevel(canvas))
    layer.overlay = overlay
    local sinceCheck = CHECK_SECONDS
    ns.SetUpdateScript(overlay, definition.label, function(_, elapsed)
      -- Zoom eines Kartenaddons ohne Blizzards Zoom-Ereignis: jedes Bild nur die Skalierung vergleichen
      if placedScale and pinScale() ~= placedScale then place(overlay:GetWidth(), overlay:GetHeight()) end
      sinceCheck = sinceCheck + elapsed
      if sinceCheck < CHECK_SECONDS then return end
      sinceCheck = 0
      ns.SafeCall(layer.Refresh)
    end)
    -- Kartenwechsel sofort (Post-Hook auf MapCanvasMixin:OnMapChanged, alle Zweige), Größe über das eigene Rahmen-Event;
    -- der gedrosselte Takt bleibt nur für neue Daten (billiger Vergleich, läuft nur bei offener Karte)
    if map.OnMapChanged then
      hooksecurefunc(map, "OnMapChanged", function()
        if layer.enabled then ns.SafeCall(layer.Refresh) end
      end)
    end
    overlay:SetScript("OnSizeChanged", function()
      if layer.enabled then ns.SafeCall(layer.Refresh) end
    end)
    -- Zoom: nur Größe und Lage der Punkte (MapCanvasMixin:OnCanvasScaleChanged, classic_era und forever)
    if map.OnCanvasScaleChanged then
      hooksecurefunc(map, "OnCanvasScaleChanged", function()
        if layer.enabled and overlay:IsShown() then ns.SafeCall(place, overlay:GetWidth(), overlay:GetHeight()) end
      end)
    end
    ns.Debug("map", "%s attached", definition.label)
  end

  function layer.SetEnabled(enabled)
    layer.enabled = enabled and true or false
    if layer.enabled then attach() end
    if layer.overlay then
      layer.overlay:SetShown(layer.enabled)
      layer.Forget()
    end
  end

  layer.attach = attach
  return layer
end

function MapPins.Create(definition)
  local layer = newLayer(definition)
  table.insert(layers, layer)
  return layer
end

ns.RegisterEvent("ADDON_LOADED", function(name)
  if name ~= "Blizzard_WorldMap" then return end
  for _, layer in ipairs(layers) do
    if layer.enabled then layer.SetEnabled(true) end
  end
end)
