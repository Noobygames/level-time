-- Aura-Bilder (Sprites) für Stapel-Auren (Assist/StackAuras.lua): Themen, Anordnungen (Layouts) und Dateipfade.
-- Je Thema liegen unter Media\Auras\ nur wenige kleine Bilder (128x128 mit Alpha, für Blend-Modus ADD):
-- <Thema>_Motif1/2 (ein Motiv, Spitze zeigt nach oben), <Thema>_Max (voller Leucht-Kranz) und <Thema>_Arc (oberer Bogen).
-- Die Anordnung setzt Compose zusammen: Motive werden im Abstand MOTIF_RADIUS von der Mitte platziert und gedreht.
-- ACHTUNG: LAYOUTS, PROC, MOTIF_* und die Variantenregel (k + j) % 2 stehen auch in tools/artwork/aura.go (auraLayouts,
-- auraProcAngles) und der Vorschau tools/artwork/aura_preview.go; beide Seiten gemeinsam ändern (kein Test prüft das).
local _, ns = ...
if ns.INERT then return end

local AuraSprites = {}
ns.AuraSprites = AuraSprites

local FOLDER = "Interface\\AddOns\\CooldownTime\\Media\\Auras\\"

-- Reihenfolge fest (Vertrag mit den Bilddateien); color = Grundfarbe für SetVertexColor
AuraSprites.THEMES = {
  { key = "Lightning", color = { 0.45, 0.7, 1 } },
  { key = "Fire", color = { 1, 0.45, 0.1 } },
  { key = "Frost", color = { 0.5, 0.85, 1 } },
  { key = "Arcane", color = { 0.7, 0.45, 1 } },
  { key = "Nature", color = { 0.4, 0.9, 0.4 } },
  { key = "Holy", color = { 1, 0.9, 0.5 } },
  { key = "Shadow", color = { 0.6, 0.3, 0.9 } },
  { key = "Fel", color = { 0.5, 1, 0.2 } },
  { key = "Blood", color = { 0.85, 0.1, 0.15 } },
  { key = "Lunar", color = { 0.8, 0.85, 1 } },
}

local MOTIF_SIZE = 128    -- Kantenlänge der Motivbilder (Pixel)
local MOTIF_RADIUS = 84   -- Abstand der Motivmitte von der Mitte des Ankers
local WREATH_SIZE = 256   -- Kranzbilder füllen den ganzen Anker
local VARIANTS = 2
local PROC_SCALE = 1.05

-- Winkel in Grad, mathematisch: 0 = rechts, 90 = oben, gegen den Uhrzeigersinn. steps[k] = Motive der Stufe k;
-- das Motiv wird um (Winkel - 90) Grad gedreht (Spitze nach außen). wreaths = Kranz der Stufe Max: Bild und Drehung.
-- Ring: zwei Motive je Stufe verteilt um den ganzen Ring. Top: eins je Stufe auf dem oberen Bogen, von links nach rechts.
-- Sides: je Stufe links und rechts ein Motiv, von unten nach oben gestapelt.
AuraSprites.LAYOUTS = {
  Ring = {
    steps = { { 90, -90 }, { 18, -162 }, { 54, -126 }, { -18, 162 }, { -54, 126 } },
    wreaths = { { file = "Max", rotation = 0 } },
  },
  Top = {
    steps = { { 150 }, { 120 }, { 90 }, { 60 }, { 30 } },
    wreaths = { { file = "Arc", rotation = 0 } },
  },
  Sides = {
    steps = { { -50, 230 }, { -25, 205 }, { 0, 180 }, { 25, 155 }, { 50, 130 } },
    wreaths = { { file = "Arc", rotation = -90 }, { file = "Arc", rotation = 90 } },
  },
}
AuraSprites.PROC = { 60, 0, -60, -120, 180, 120 }  -- Proc ohne Stapel: sechs Motive im Ring, etwas größer

-- name = "Motif1", "Motif2", "Max" oder "Arc"
function AuraSprites.Path(themeKey, name)
  return FOLDER .. themeKey .. "_" .. name .. ".tga"
end

local function newTexture(parent, themeKey, name, size)
  local texture = parent:CreateTexture(nil, "ARTWORK")
  texture:SetTexture(AuraSprites.Path(themeKey, name))
  texture:SetBlendMode("ADD")
  texture:SetSize(size, size)
  return texture
end

local function placeMotif(parent, themeKey, variant, angle, scale)
  local texture = newTexture(parent, themeKey, "Motif" .. (variant + 1), MOTIF_SIZE * scale)
  local radians = math.rad(angle)
  texture:SetPoint("CENTER", parent, "CENTER", MOTIF_RADIUS * math.cos(radians), MOTIF_RADIUS * math.sin(radians))
  texture:SetRotation(math.rad(angle - 90))
  return texture
end

-- Texturen einer Stufe (step = 1..5, "Max" oder "Proc") als Kinder von parent; liefert die Liste der Texturen
function AuraSprites.Compose(parent, themeKey, layoutName, step)
  local textures = {}
  if step == "Proc" then
    for i, angle in ipairs(AuraSprites.PROC) do
      textures[i] = placeMotif(parent, themeKey, (i - 1) % VARIANTS, angle, PROC_SCALE)
    end
  elseif step == "Max" then
    for i, wreath in ipairs(AuraSprites.LAYOUTS[layoutName].wreaths) do
      local texture = newTexture(parent, themeKey, wreath.file, WREATH_SIZE)
      texture:SetPoint("CENTER", parent, "CENTER")
      texture:SetRotation(math.rad(wreath.rotation))
      textures[i] = texture
    end
  else
    for j, angle in ipairs(AuraSprites.LAYOUTS[layoutName].steps[step]) do
      textures[j] = placeMotif(parent, themeKey, (step + j - 1) % VARIANTS, angle, 1)
    end
  end
  return textures
end

function AuraSprites.Color(themeKey)
  for _, theme in ipairs(AuraSprites.THEMES) do
    if theme.key == themeKey then return theme.color end
  end
  return { 1, 1, 1 }
end
