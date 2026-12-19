-- Wirkungen einer Regel: großes Symbol (mit pulsierendem Leuchten) und farbiger Leuchtrand am Bildschirmrand.
-- Build() legt sie unter einem beliebigen Elternrahmen an: ohne Sperre unter dem Anzeige-Anker (Lua schaltet sie),
-- im Kampf unter dem Knopf von Blizzards Aura-Container (Blizzard blendet den Knopf selbst ein und aus).
-- Der Ton kommt hier nur als Hilfsfunktion; im Kampf spielt ihn C_UnitAuras.AddAuraSound (AuraAlerts.lua).
CooldownTimeCore.Define("UI/AlertEffects", function(_, ns)

local Effects = {}
ns.AlertEffects = Effects

Effects.DEFAULT_ICON_SIZE = 56
Effects.ICON_GAP = 8
local GLOW_SCALE = 1.7
local GLOW_TEXTURE = "Interface\\Buttons\\UI-ActionButton-Border"
local PULSE_SECONDS = 0.9  -- eine Richtung (hell -> gedämpft)
local PULSE_LOW_ALPHA = 0.6
local SCALE_PULSE_SECONDS = 0.5  -- Blizzard (SpellActivationOverlay.xml): Scale 1.08 und zurück, je 0,5 s, IN_OUT
local SCALE_PULSE_UP = 1.08
local PULSE_CYCLES = 3  -- danach (ohne endless) steht das Leuchten ruhig bei voller Deckkraft, bis es wieder gezeigt wird
Effects.EDGE_WIDTH = 90  -- Streifenbreite des Leuchtrands am Bildschirm (die Vorschau zeigt ihn verkleinert)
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

-- Gemeinsamer Abspieler (Alarmton und Aura-Töne, Assist/AuraSounds.lua); channel Standard: der eingestellte Kanal (asChannel)
function Effects.PlayFile(file, channel)
  if PlaySoundFile and file then PlaySoundFile(file, channel or (ns.db and ns.db.asChannel) or "Master") end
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

-- Sanftes Pulsieren (Alpha hin und her) für einen Rahmen oder eine Textur, nach PULSE_CYCLES Durchgängen Schluss
-- (Stop setzt die volle Deckkraft zurück); jedes Play beginnt neu. Auch für die Stufe "Max" der Stapel-Auren.
-- frame: startet bei jedem Show neu und endet mit Hide; wanted(): nur pulsieren, solange es true liefert;
-- endless(): solange es true liefert, pulsiert es ohne Ende (bis Stop). Hat die Textur einen Zwilling (region.shadow, die
-- dunkle Grundform der Stapel-Auren), pulsiert er im Gleichschritt. scale: statt der Deckkraft pulsiert die Größe wie
-- Blizzards Aktivierungsleuchten (SetScale ist relativ: erst 1,08, dann 1/1,08). Rückgabe: Animationsgruppe.
function Effects.Pulse(region, frame, wanted, endless, scale)
  local group = region:CreateAnimationGroup()
  -- REPEAT mit zwei Schritten (gedämpft, dann wieder hell): ein OnLoop = ein ganzer Durchgang (bei BOUNCE ist nicht
  -- dokumentiert, ob OnLoop je Richtung kommt)
  group:SetLooping("REPEAT")
  local twin = rawget(region, "shadow")
  local steps = scale and { SCALE_PULSE_UP, 1 / SCALE_PULSE_UP } or { { 1, PULSE_LOW_ALPHA }, { PULSE_LOW_ALPHA, 1 } }
  for order, step in ipairs(steps) do
    for _, target in ipairs({ region, twin or false }) do
      if target then
        local anim = group:CreateAnimation(scale and "Scale" or "Alpha")
        if target ~= region then anim:SetTarget(target) end
        if scale then
          anim:SetScale(step, step)
          anim:SetSmoothing("IN_OUT")
          anim:SetDuration(SCALE_PULSE_SECONDS)
        else
          anim:SetFromAlpha(step[1])
          anim:SetToAlpha(step[2])
          anim:SetDuration(PULSE_SECONDS)
        end
        anim:SetOrder(order)
      end
    end
  end
  local cycles = 0
  group:SetScript("OnPlay", function() cycles = 0 end)
  group:SetScript("OnLoop", function(self)
    cycles = cycles + 1
    if cycles >= PULSE_CYCLES and not (endless and endless()) then self:Stop() end
  end)
  local function start()
    group:Stop()  -- ein laufendes Play würde nicht neu beginnen
    if not wanted or wanted() then group:Play() end
  end
  start()
  if frame then
    pcall(frame.HookScript, frame, "OnShow", start)
    pcall(frame.HookScript, frame, "OnHide", function() group:Stop() end)
  end
  return group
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
    if horizontal then texture:SetWidth(width or Effects.EDGE_WIDTH) else texture:SetHeight(width or Effects.EDGE_WIDTH) end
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
--   warning          Warn-Stil für "fehlt": rötliches Symbol ohne Leuchten außerhalb des Symbols (pulsiert nur mit Leuchtart Symbol)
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
      -- Warn-Symbol pulsiert nur mit der Leuchtart "Symbol" (Editor); Standard der Klassen-Sets: ruhig
      Effects.Pulse(icon, icon, function() return ns.RuleConfig.PulseOn(rule) end)
    elseif effects.glow then
      local glow = icon:CreateTexture(nil, "OVERLAY")
      glow:SetTexture(GLOW_TEXTURE)
      glow:SetBlendMode("ADD")
      glow:SetSize(Effects.IconSize() * GLOW_SCALE, Effects.IconSize() * GLOW_SCALE)
      glow:SetPoint("CENTER", icon, "CENTER")
      glow:SetVertexColor(color[1], color[2], color[3])
      Effects.Pulse(glow, icon)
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
end)
