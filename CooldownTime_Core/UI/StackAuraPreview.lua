-- Vorschau der Stapel-Auren in den Einstellungen (Seite "Auren", festes Feld rechts über builder.SetSidePanel): je
-- Stapel-Aura der Klasse ein Kasten mit der gewählten Schadensart, dem Stil und der Form, der die Stapel 0..max immer
-- wieder durchspielt und bei vollen Stapeln die pulsierende Stufe "Max" zeigt. Unabhängig von gelernten Zaubern, vom
-- Kampf und vom Schalter "Aktiv" (aus = blass), damit jede Auswahl sofort sichtbar ist.
-- Takt über ns.Every; gearbeitet wird nur, solange das Feld sichtbar ist. Der Aufbau legt nur Rahmen an (Level Time baut
-- den Reiter schon vor PLAYER_LOGIN), die Bilder entstehen beim ersten Zeichnen.
CooldownTimeCore.Define("UI/StackAuraPreview", function(_, ns)
local L = ns.L
local function pulseEndless() return ns.db and ns.db.saPulseEndless end
local Sprites = ns.AuraSprites

local Preview = {}
ns.StackAuraPreview = Preview

local WIDTH = 200          -- Breite des Felds; Kasten quadratisch
local SPRITE_SIZE = 256    -- Ankergröße der Bilder (UI/AuraSprites.lua), im Kasten verkleinert
local STEP_SECONDS = 0.5   -- ein Stapel je Takt
local HOLD_FULL_STEPS = 4  -- so viele Takte zusätzlich bleibt die volle Stufe stehen
local DISABLED_ALPHA = 0.35
local BACKDROP = { 0, 0, 0, 0.45 }
local GAP = ns.Widgets.GROUP_GAP

local panel, title, strip
local boxes = {}  -- je Regel: { rule, maxStacks, sprite, label, count, layers = { [Stufe] = Texturen }, maxLayer, style, stacks }
local tick = 0

local function styleOf(rule)
  return ns.StackAuras.Theme(rule), ns.StackAuras.Style(rule), ns.StackAuras.Layout(rule)
end

-- Bilder an die gewählte Schadensart / Stil / Form anpassen (vorhandene Texturen werden neu gestaltet)
local function compose(box)
  local theme, style, layout = styleOf(box.rule)
  local key = theme .. "/" .. style .. "/" .. layout
  if key == box.style then return end
  box.style = key
  local function layer(step, textures)
    local list, count = Sprites.Compose(box.sprite, theme, style, layout, step, textures)
    list.n = count
    return list
  end
  for step = 1, box.maxStacks do box.layers[step] = layer(step, box.layers[step]) end
  box.maxLayer = layer("Max", box.maxLayer)
  for _, texture in ipairs(box.maxLayer) do
    -- wie im Spiel (StackAuras.lua): Skalierungspuls, endlos je nach Einstellung saPulseEndless
    if not rawget(texture, "pulseGroup") then texture.pulseGroup = ns.AlertEffects.Pulse(texture, nil, nil, pulseEndless, true) end
  end
end

local function showLayer(layer, shown)
  for i, texture in ipairs(layer) do texture:SetShown(shown and i <= layer.n) end
end

-- Stapel des aktuellen Takts: 0, 1..max, dann max noch HOLD_FULL_STEPS Takte
local function stacksAt(maxStacks)
  return math.min(tick % (maxStacks + 1 + HOLD_FULL_STEPS), maxStacks)
end

local function draw(box)
  compose(box)
  local stacks = stacksAt(box.maxStacks)
  box.stacks = stacks
  for step, layer in ipairs(box.layers) do showLayer(layer, step <= stacks) end
  local full = stacks >= box.maxStacks
  showLayer(box.maxLayer, full)
  if full then
    for i = 1, box.maxLayer.n do
      local group = box.maxLayer[i].pulseGroup
      if not group:IsPlaying() then group:Play() end
    end
  end
  box.count:SetText(L.CT_SA_PREVIEW_STACKS:format(stacks, box.maxStacks))
  box.frame:SetAlpha(ns.db and ns.db.saEnabled == false and DISABLED_ALPHA or 1)
end

-- Neu zeichnen (Auswahl geändert, Seite gezeigt)
function Preview.Refresh()
  if not panel then return end
  if strip then strip.Refresh() end
  title:SetText(#boxes > 0 and L.CT_SA_PREVIEW or "")
  for _, box in ipairs(boxes) do
    box.label:SetText(L[box.rule.nameKey])
    draw(box)
  end
end

local function step()
  if not panel or not panel:IsVisible() then return end
  tick = tick + 1
  Preview.Refresh()
end

local function newBox(frame, rule, previous)
  local box = { rule = rule, maxStacks = ns.StackAuras.MaxStacks(rule), layers = {} }
  box.label = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  box.label:SetPoint("TOPLEFT", previous, "BOTTOMLEFT", 0, -GAP)
  box.frame = CreateFrame("Frame", nil, frame)
  box.frame:SetSize(WIDTH, WIDTH)
  box.frame:SetPoint("TOPLEFT", box.label, "BOTTOMLEFT", 0, -GAP / 2)
  local background = box.frame:CreateTexture(nil, "BACKGROUND")
  background:SetAllPoints()
  background:SetColorTexture(unpack(BACKDROP))
  box.sprite = CreateFrame("Frame", nil, box.frame)
  box.sprite:SetSize(SPRITE_SIZE, SPRITE_SIZE)
  box.sprite:SetScale(WIDTH / SPRITE_SIZE)
  box.sprite:SetPoint("CENTER")
  box.count = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  box.count:SetPoint("TOP", box.frame, "BOTTOM", 0, -GAP / 2)
  return box
end

-- Feld auf der aktuellen Seite anlegen; rules = StackAuras.Rules() (kann leer sein), barSpec = Leiste oben im Feld
-- (UI/BarPreview.lua, nil = keine)
function Preview.Build(builder, rules, barSpec)
  builder.SetSidePanel({
    width = WIDTH,
    build = function(frame)
      panel = frame
      local previous
      if barSpec then
        strip = ns.BarPreview.New(frame, barSpec)
        previous = strip.bottom
      end
      title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
      if previous then title:SetPoint("TOPLEFT", previous, "BOTTOMLEFT", 0, -GAP) else title:SetPoint("TOPLEFT") end
      previous = title
      for _, rule in ipairs(rules) do
        local box = newBox(frame, rule, previous)
        boxes[#boxes + 1] = box
        previous = box.count
      end
    end,
    refresh = Preview.Refresh,
  })
end

-- Zustand für Tests: je Kasten Stapel, gezeigte Stufen, Stufe "Max" sichtbar, Bildpfad der ersten Stufe
function Preview.State()
  local list = {}
  for _, box in ipairs(boxes) do
    local shown, visiblePaths = 0, {}
    for _, layer in ipairs(box.layers) do
      if layer[1] and layer[1]:IsShown() then shown = shown + 1 end
    end
    for _, layer in ipairs({ box.maxLayer, unpack(box.layers) }) do
      for _, texture in ipairs(layer) do
        if texture:IsShown() then visiblePaths[#visiblePaths + 1] = texture:GetTexture() end
      end
    end
    list[#list + 1] = { id = box.rule.id, stacks = box.stacks, shownSteps = shown,
      max = box.maxLayer ~= nil and box.maxLayer[1]:IsShown(), path = box.layers[1] and box.layers[1][1]:GetTexture(),
      alpha = box.frame:GetAlpha(), visible = panel:IsVisible(), visiblePaths = visiblePaths }
  end
  return list
end

ns.Every(STEP_SECONDS, step)
end)
