-- Wirkungen einer Regel: großes Symbol (mit pulsierendem Leuchten) und farbiger Leuchtrand am Bildschirmrand.
-- Build() legt sie unter einem beliebigen Elternrahmen an: ohne Sperre unter dem Anzeige-Anker (Lua schaltet sie),
-- im Kampf unter dem Knopf von Blizzards Aura-Container (Blizzard blendet den Knopf selbst ein und aus).
-- Der Ton kommt hier nur als Hilfsfunktion; im Kampf spielt ihn C_UnitAuras.AddAuraSound (AuraAlerts.lua).
local _, ns = ...
if ns.INERT then return end

local Effects = {}
ns.AlertEffects = Effects

Effects.DEFAULT_ICON_SIZE = 56
Effects.ICON_GAP = 8
local GLOW_SCALE = 1.7
local GLOW_TEXTURE = "Interface\\Buttons\\UI-ActionButton-Border"
local PULSE_SECONDS = 0.6
local PULSE_LOW_ALPHA = 0.3
local EDGE_WIDTH = 90
local EDGE_ALPHA = 0.55
local TEXT_INSET = 2
local WARNING_TINT = { 1, 0.35, 0.35 }
-- Wählbare Töne: Datei-IDs aus UI/SoundList.lua, je mit Überschrift der Kategorie (groupKey); Eintrag { file, nameKey, groupKey }
Effects.SOUNDS = {}
for _, sound in ipairs(ns.SoundList.ENTRIES) do
  Effects.SOUNDS[#Effects.SOUNDS + 1] = { file = sound.file, nameKey = "CT_SOUND_" .. sound.name,
    groupKey = "CT_SOUND_CAT_" .. sound.category }
end
local BUILTIN_COUNT = #Effects.SOUNDS

-- Töne anderer Addons anhängen, falls LibSharedMedia zur Laufzeit da ist (nicht eingebettet). Die Daten sind meist Pfade
-- (Text) und gehen als soundFileName an AddAuraSound (AuraSoundInfo). Name = LSM-Schlüssel (L liefert fehlende Texte
-- als Schlüssel). Idempotent: ein früherer Anhang wird verworfen.
function Effects.AddSharedMedia()
  for index = #Effects.SOUNDS, BUILTIN_COUNT + 1, -1 do Effects.SOUNDS[index] = nil end
  local lsm = LibStub and LibStub("LibSharedMedia-3.0", true)
  if not (lsm and lsm.List and lsm.Fetch) then return end
  for _, name in ipairs(lsm:List("sound")) do
    local file = name ~= "None" and lsm:Fetch("sound", name, true)
    if file then Effects.SOUNDS[#Effects.SOUNDS + 1] = { file = file, nameKey = name, groupKey = "CT_SOUND_CAT_LSM" } end
  end
end
ns.OnLogin(Effects.AddSharedMedia)

-- Ton für C_UnitAuras.AddAuraSound: Datei-ID als soundFileID, Pfad (LibSharedMedia) als soundFileName
function Effects.AuraSoundInfo(info, file)
  if type(file) == "string" then info.soundFileName = file else info.soundFileID = file end
  return info
end

function Effects.IconSize()
  return ns.db and ns.db.iconSize or Effects.DEFAULT_ICON_SIZE
end

function Effects.SoundFile()
  return ns.db and ns.db.soundFile or Effects.SOUNDS[1].file
end

-- Gemeinsamer Abspieler (Alarmton und Aura-Töne, Assist/AuraSounds.lua); channel Standard "Master"
function Effects.PlayFile(file, channel)
  if PlaySoundFile and file then PlaySoundFile(file, channel or "Master") end
end

function Effects.PlaySound()
  Effects.PlayFile(Effects.SoundFile())
end

-- Symbol (und Leuchten) auf die eingestellte Größe bringen; anchor/offsetX wie bei Build
function Effects.Resize(parts, anchor, offsetX)
  local size = Effects.IconSize()
  if not parts.icon then return end
  parts.icon:SetSize(size, size)
  parts.icon:SetPoint("CENTER", anchor, "CENTER", offsetX, 0)
  if parts.glow then parts.glow:SetSize(size * GLOW_SCALE, size * GLOW_SCALE) end
end

-- Pulsieren (Alpha hin und her) für einen Rahmen oder eine Textur; startet bei Show, falls der Rahmen noch versteckt ist
local function pulse(region, frame)
  local group = region:CreateAnimationGroup()
  group:SetLooping("BOUNCE")
  local alpha = group:CreateAnimation("Alpha")
  alpha:SetFromAlpha(1)
  alpha:SetToAlpha(PULSE_LOW_ALPHA)
  alpha:SetDuration(PULSE_SECONDS)
  group:Play()
  pcall(frame.HookScript, frame, "OnShow", function() group:Play() end)
end

-- Farbverlauf von der Kante nach innen; coloredFirst = die erste Seite (links bzw. unten) ist farbig
local function fade(texture, orientation, coloredFirst, color)
  local r, g, b = color[1], color[2], color[3]
  texture:SetColorTexture(1, 1, 1, 1)
  local solid, clear = CreateColor(r, g, b, EDGE_ALPHA), CreateColor(r, g, b, 0)
  local ok = pcall(texture.SetGradient, texture, orientation, coloredFirst and solid or clear,
    coloredFirst and clear or solid)
  if not ok then texture:SetColorTexture(r, g, b, EDGE_ALPHA / 2) end
end

local function buildEdge(parent, color, anchor, width)
  local edge = CreateFrame("Frame", nil, parent)
  edge:SetAllPoints(anchor or UIParent)
  edge.strips = {}  -- für Recolor
  local function strip(first, second, horizontal, coloredFirst)
    local texture = edge:CreateTexture(nil, "BACKGROUND")
    texture:SetPoint(first, edge, first)
    texture:SetPoint(second, edge, second)
    if horizontal then texture:SetWidth(width or EDGE_WIDTH) else texture:SetHeight(width or EDGE_WIDTH) end
    local orientation = horizontal and "HORIZONTAL" or "VERTICAL"
    fade(texture, orientation, coloredFirst, color)
    edge.strips[#edge.strips + 1] = { texture = texture, orientation = orientation, coloredFirst = coloredFirst }
  end
  strip("TOPLEFT", "BOTTOMLEFT", true, true)
  strip("TOPRIGHT", "BOTTOMRIGHT", true, false)
  strip("TOPLEFT", "TOPRIGHT", false, false)
  strip("BOTTOMLEFT", "BOTTOMRIGHT", false, true)
  return edge
end

-- Wirkungen der Regel unter parent anlegen (sichtbar; der Aufrufer schaltet sie). options:
--   anchor, offsetX  Symbol mittig auf anchor, um offsetX verschoben
--   edgeParent       Elternrahmen des Rands (Standard parent; ein skalierter Anker würde den Rand mitskalieren)
--   edgeAnchor, edgeWidth  Rand füllt diesen Rahmen (Standard der ganze Bildschirm) mit dieser Streifenbreite (Vorschau im Editor)
--   effects          statt rule.effects (z.B. nur Symbol als Abdeckung)
--   warning          Warn-Stil für "fehlt": rötliches, pulsierendes Symbol ohne Leuchten außerhalb des Symbols
-- Rückgabe { icon = Rahmen, edge = Rahmen, texture = Textur, glow = Textur }; fehlende Teile sind nil.
function Effects.Build(parent, rule, options)
  local effects = options.effects or rule.effects
  local color = ns.RuleConfig.Color(rule)
  local parts = {}
  if effects.icon then
    local icon = CreateFrame("Frame", nil, parent)
    icon:SetSize(Effects.IconSize(), Effects.IconSize())
    icon:SetPoint("CENTER", options.anchor, "CENTER", options.offsetX or 0, 0)
    local texture = icon:CreateTexture(nil, "ARTWORK")
    texture:SetAllPoints()
    parts.icon, parts.texture = icon, texture
    parts.text = icon:CreateFontString(nil, "OVERLAY", "NumberFontNormalLarge")  -- Restzeit/Stapel (SetText)
    parts.text:SetPoint("BOTTOM", icon, "BOTTOM", 0, TEXT_INSET)
    if options.warning then
      texture:SetDesaturated(true)
      texture:SetVertexColor(WARNING_TINT[1], WARNING_TINT[2], WARNING_TINT[3])
      pulse(icon, icon)
    elseif effects.glow then
      local glow = icon:CreateTexture(nil, "OVERLAY")
      glow:SetTexture(GLOW_TEXTURE)
      glow:SetBlendMode("ADD")
      glow:SetSize(Effects.IconSize() * GLOW_SCALE, Effects.IconSize() * GLOW_SCALE)
      glow:SetPoint("CENTER", icon, "CENTER")
      glow:SetVertexColor(color[1], color[2], color[3])
      pulse(glow, icon)
      parts.glow = glow
    end
  end
  if effects.edge then parts.edge = buildEdge(options.edgeParent or parent, color, options.edgeAnchor, options.edgeWidth) end
  return parts
end

function Effects.SetIcon(parts, texture)
  if parts.texture and texture then parts.texture:SetTexture(texture) end
end

-- edgeOn = false: der Leuchtrand bleibt aus (Leuchtart des Editors)
function Effects.SetShown(parts, shown, edgeOn)
  if parts.icon then parts.icon:SetShown(shown) end
  if parts.edge then parts.edge:SetShown(shown and edgeOn ~= false) end
end

-- Restzeit/Stapel im Symbol ("" = leer)
function Effects.SetText(parts, text)
  if parts.text then ns.Widgets.SetTextIfChanged(parts.text, text or "") end
end

-- Farbe von Leuchten und Rand neu setzen
function Effects.Recolor(parts, color)
  if parts.glow then parts.glow:SetVertexColor(color[1], color[2], color[3]) end
  if parts.edge then
    for _, strip in ipairs(parts.edge.strips) do fade(strip.texture, strip.orientation, strip.coloredFirst, color) end
  end
end
