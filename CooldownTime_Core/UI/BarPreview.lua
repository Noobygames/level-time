-- Vorschau einer Symbolleiste in den Einstellungen (Seiten "Abklingzeiten" und "Auren", festes Feld rechts über
-- builder.SetSidePanel): Beispielsymbole mit Zaubern der Klasse, Größe, Abstand und Wachstumsrichtung aus den aktuellen
-- Einstellungen (dieselbe Anordnung wie Assist/CooldownBar.lua und Assist/AuraBar.lua), ein Swipe läuft immer wieder neu.
-- Reine Lua-Rahmen, nichts von Blizzards Aura-Containern. Gezeichnet wird bei Änderungen (ns.RegisterApply, Refresh) und
-- im Takt über ns.Every, aber nur solange das Feld sichtbar ist.
CooldownTimeCore.Define("UI/BarPreview", function(_, ns)
local L = ns.L

local BarPreview = {}
ns.BarPreview = BarPreview

BarPreview.WIDTH = 200  -- Breite des Felds
local AREA_HEIGHT = 120  -- Platz für die Leiste; größere Leisten werden verkleinert gezeigt
local GAP = 8
local SWIPE_SECONDS = 12
local TICK_SECONDS = 1
local DISABLED_ALPHA = 0.35
local MISSING_ALPHA = 0.45
local GLOW_ALPHA = 0.6
local FALLBACK_ICON = 134400  -- Fragezeichen, falls die Klasse zu wenige Zauber kennt
local SAMPLE_ICONS = 5
local BACKDROP = { 0, 0, 0, 0.45 }
local GROW = {  -- wie in den Leisten: Ankerpunkt des ersten Symbols, Schritt in x/y
  right = { "TOPLEFT", 1, 0 }, left = { "TOPRIGHT", -1, 0 }, down = { "TOPLEFT", 0, -1 }, up = { "BOTTOMLEFT", 0, 1 },
}

local instances = {}
local swipeEnds = {}  -- [Knopf] = Zeitpunkt, an dem der Swipe endet (nil = kein Swipe)

-- Beispielsymbole: Zauber der Klasse (Voreinstellungen zuerst), aufgefüllt mit dem Fragezeichen
function BarPreview.SampleTextures()
  local textures = {}
  for _, row in ipairs(ns.CooldownSpells.PickerList()) do
    local texture = C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(row.spellId)
    if texture then textures[#textures + 1] = texture end
    if #textures >= SAMPLE_ICONS then break end
  end
  while #textures < SAMPLE_ICONS do textures[#textures + 1] = FALLBACK_ICON end
  return textures
end

-- Plätze der Symbole: entries = { { line, slot } ... }; Rückgabe Liste { x, y } (Versatz zur Ecke point), Ecke, Breite, Höhe.
-- Zeilen liegen quer zur Wachstumsrichtung untereinander (bzw. nebeneinander), wie in Assist/AuraBar.lua.
function BarPreview.Positions(entries, size, gap, grow)
  local point, stepX, stepY = unpack(GROW[grow] or GROW.right)
  local acrossX, acrossY = stepY ~= 0 and 1 or 0, stepX ~= 0 and -1 or 0
  local places, longest, lines = {}, 0, 0
  for index, entry in ipairs(entries) do
    local along, across = entry.slot * (size + gap), entry.line * (size + gap)
    places[index] = { x = stepX * along + acrossX * across, y = stepY * along + acrossY * across }
    longest, lines = math.max(longest, entry.slot + 1), math.max(lines, entry.line + 1)
  end
  local alongExtent = longest * size + math.max(longest - 1, 0) * gap
  local acrossExtent = lines * size + math.max(lines - 1, 0) * gap
  local horizontal = stepX ~= 0
  return places, point, horizontal and alongExtent or acrossExtent, horizontal and acrossExtent or alongExtent
end

local function newButton(strip)
  local button = CreateFrame("Frame", nil, strip)
  button.icon = button:CreateTexture(nil, "ARTWORK")
  button.icon:SetAllPoints()
  button.cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
  button.cooldown:SetAllPoints()
  button.glow = button:CreateTexture(nil, "OVERLAY")
  button.glow:SetAllPoints()
  button.glow:SetTexture("Interface\\Buttons\\CheckButtonHilight")
  button.glow:SetBlendMode("ADD")
  button.glow:SetAlpha(GLOW_ALPHA)
  return button
end

-- Läuft der Swipe, bleibt er; endet er, beginnt er von vorn
local function runSwipe(button)
  local now = GetTime()
  if not swipeEnds[button] or now >= swipeEnds[button] then
    button.cooldown:SetCooldown(now, SWIPE_SECONDS)
    swipeEnds[button] = now + SWIPE_SECONDS
  end
end

-- Eintrag { texture, line, slot, cooling, dim, glow } auf einen Knopf legen
local function show(button, entry, place, point, strip, size)
  button:SetSize(size, size)
  button:ClearAllPoints()
  button:SetPoint(point, strip, point, place.x, place.y)
  button.icon:SetTexture(entry.texture)
  button.icon:SetDesaturated(entry.dim == true)
  button:SetAlpha(entry.dim and MISSING_ALPHA or 1)
  button.glow:SetShown(entry.glow == true)
  if entry.cooling then
    runSwipe(button)
  else
    button.cooldown:Clear()
    swipeEnds[button] = nil
  end
  button:Show()
end

-- Neu zeichnen: entries kommen aus spec.entries(db, textures)
local function draw(preview)
  local spec, db = preview.spec, ns.db
  if not db then return end
  preview.title:SetText(L[spec.titleKey])
  local entries = spec.entries(db, BarPreview.SampleTextures())
  local size, gap = db[spec.sizeKey], db[spec.gapKey]
  local places, point, width, height = BarPreview.Positions(entries, size, gap, db[spec.growKey])
  local scale = math.min(1, BarPreview.WIDTH / math.max(width, 1), AREA_HEIGHT / math.max(height, 1))
  preview.strip:SetScale(scale)
  preview.strip:SetSize(math.max(width, 1), math.max(height, 1))
  for index, entry in ipairs(entries) do
    preview.buttons[index] = preview.buttons[index] or newButton(preview.strip)
    show(preview.buttons[index], entry, places[index], point, preview.strip, size)
  end
  for index = #entries + 1, #preview.buttons do preview.buttons[index]:Hide() end
  preview.frame:SetAlpha(spec.enabled(db) and 1 or DISABLED_ALPHA)
  preview.shown = #entries
end

-- Titel, Hintergrund und Leiste oben in frame anlegen; Rückgabe: Vorschau-Objekt mit
-- bottom (Rahmen, unter dem weitere Felder beginnen können) und Refresh().
-- spec = { titleKey, sizeKey, gapKey, growKey, enabled(db), entries(db, textures) -> { { texture, line, slot, cooling, dim, glow } } }
function BarPreview.New(frame, spec)
  local preview = { spec = spec, buttons = {} }
  preview.title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  preview.title:SetPoint("TOPLEFT")
  preview.frame = CreateFrame("Frame", nil, frame)
  preview.frame:SetSize(BarPreview.WIDTH, AREA_HEIGHT)
  preview.frame:SetPoint("TOPLEFT", preview.title, "BOTTOMLEFT", 0, -GAP / 2)
  local background = preview.frame:CreateTexture(nil, "BACKGROUND")
  background:SetAllPoints()
  background:SetColorTexture(unpack(BACKDROP))
  preview.strip = CreateFrame("Frame", nil, preview.frame)
  preview.strip:SetPoint("CENTER")
  preview.bottom = preview.frame
  function preview.Refresh() draw(preview) end
  instances[#instances + 1] = preview
  return preview
end

-- Eigenes Feld für eine Seite ohne weitere Vorschau
function BarPreview.Build(builder, spec)
  local preview
  builder.SetSidePanel({
    width = BarPreview.WIDTH,
    build = function(frame) preview = BarPreview.New(frame, spec) end,
    refresh = function() preview.Refresh() end,
  })
end

-- Abklingzeiten-Leiste: fünf Symbole, das zweite und vierte laufen; "nur bei Abklingzeit" lässt die bereiten weg
BarPreview.COOLDOWNS = {
  titleKey = "CT_BAR_PREVIEW", sizeKey = "cdIconSize", gapKey = "cdSpacing", growKey = "cdGrow",
  enabled = function(db) return db.cdBarShow end,
  entries = function(db, textures)
    local list = {}
    for index, texture in ipairs(textures) do
      local cooling = index % 2 == 0
      if cooling or not db.cdOnlyActive then
        list[#list + 1] = { texture = texture, line = 0, slot = #list, cooling = cooling,
          glow = db.cdReadyGlow and not cooling }
      end
    end
    return list
  end,
}

-- Aura-Leiste: Zeile Buffs (zwei da, ein fehlender abgedunkelt) und darunter Zeile Debuffs, je nach Schaltern
BarPreview.AURAS = {
  titleKey = "CT_AB_PREVIEW", sizeKey = "abIconSize", gapKey = "abSpacing", growKey = "abGrow",
  enabled = function(db) return db.abShowBuffs or db.abShowDebuffs end,
  entries = function(db, textures)
    local list, line = {}, 0
    if db.abShowBuffs then
      list[#list + 1] = { texture = textures[1], line = 0, slot = 0, cooling = true }
      list[#list + 1] = { texture = textures[2], line = 0, slot = 1, cooling = true }
      if db.abShowMissing then list[#list + 1] = { texture = textures[3], line = 0, slot = 2, dim = true } end
      line = 1
    end
    if db.abShowDebuffs then
      list[#list + 1] = { texture = textures[4], line = line, slot = 0, cooling = true }
      list[#list + 1] = { texture = textures[5], line = line, slot = 1, cooling = true }
    end
    return list
  end,
}

-- Zustand für Tests: Anzahl gezeigter Symbole, ihre Plätze und Größe, Swipe-Symbole
function BarPreview.State(preview)
  local list = {}
  for index = 1, preview.shown or 0 do
    local button = preview.buttons[index]
    local _, _, _, x, y = button:GetPoint(1)
    list[index] = { x = x, y = y, size = button:GetWidth(), cooling = swipeEnds[button] ~= nil, alpha = button:GetAlpha(),
      glow = button.glow:IsShown() }
  end
  return { buttons = list, scale = preview.strip:GetScale(), alpha = preview.frame:GetAlpha() }
end

-- Vorschau-Objekt zu einer Vorschreibung (Tests)
function BarPreview.Instance(spec)
  for _, preview in ipairs(instances) do
    if preview.spec == spec then return preview end
  end
end

function BarPreview.RefreshAll()
  for _, preview in ipairs(instances) do
    if preview.frame:IsVisible() then draw(preview) end
  end
end

ns.RegisterApply(BarPreview.RefreshAll)
ns.Every(TICK_SECONDS, BarPreview.RefreshAll)
end)
