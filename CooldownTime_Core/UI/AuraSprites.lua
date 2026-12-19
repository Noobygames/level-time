-- Aura-Bilder (Sprites) für Stapel-Auren (Assist/StackAuras.lua): Schadensarten, Stile, Formen und Dateipfade.
-- Je Art fünf Stile (Blitz +5 klassische, 6..10), je Stil acht Formen mit je einem Bild für die Stufen 1..5 und Max:
-- Media\Auras\<Art>\<Stil>_<Form>_<Stufe>.tga (mit Alpha, für Blend-Modus ADD), eng zugeschnitten. Vier Formen wachsen
-- entlang ihres Pfads (Kreis, Kapsel, Bogen oben, Seiten), vier in ganzen Schichten (Ringe, Kapseln und Bögen
-- übereinander, Säulen nebeneinander); Schicht-Formen haben kein eigenes Max-Bild und nehmen das ihrer Grundform.
-- Jede Schicht ist schon im Bild auf ein Band um ihren Pfad begrenzt (tools/artwork layerMask): sonst verschmelzen
-- volle Stapel unter ADD zu einer weißen Fläche.
-- Lage und Größe jedes Bilds im 256er Anker stehen in UI/AuraStyleData.lua (von tools/artwork erzeugt, wie die Bilder).
-- Formen mit zwei Armen liefern nur den rechten Arm; Compose spiegelt ihn als zweite Textur nach links.
CooldownTimeCore.Define("UI/AuraSprites", function(_, ns)

local AuraSprites = {}
ns.AuraSprites = AuraSprites

local Data = ns.AuraStyleData
local FOLDER = "Interface\\AddOns\\CooldownTime_Core\\Media\\Auras\\"
local ANCHOR_SIZE = 256  -- Kantenlänge des Ankers, in dem die Lagen aus AuraStyleData gelten
local MAX_STEP = 6       -- Index der Stufe "Max" in AuraStyleData
-- Dunkle Grundform unter dem Leuchten (LT-776): alle Bilder sind ADD und verschwinden auf hellem Grund (Schnee, helle
-- Effekte); dieselbe Datei als schwarze Form mit BLEND darunter hält sie lesbar
local SHADOW_ALPHA = 0.55

-- Reihenfolge fest (Vertrag mit den Bilddateien)
AuraSprites.THEMES = {
  { key = "Lightning" },
  { key = "Fire" },
  { key = "Frost" },
  { key = "Arcane" },
  { key = "Nature" },
  { key = "Holy" },
  { key = "Shadow" },
  { key = "Fel" },
  { key = "Blood" },
  { key = "Lunar" },
}
AuraSprites.STYLES = 5
AuraSprites.SHAPES = { "Ring", "Capsule", "Top", "Sides", "RingLayers", "CapsuleLayers", "TopLayers", "SideLayers" }

function AuraSprites.IsTheme(key)
  return Data.pieces[key or ""] ~= nil
end

-- Stile einer Art: 1..STYLES neu gezeichnet, danach klassische Stile (Blitz 6..10, ohne Säulen-Formen)
function AuraSprites.StyleCount(themeKey)
  return #Data.pieces[themeKey]
end

-- Hat der Stil Bilder für die Form? (klassische Stile haben keine Säulen: Sides, SideLayers)
function AuraSprites.HasShape(themeKey, style, shape)
  return Data.pieces[themeKey][style][shape] ~= nil
end

function AuraSprites.IsShape(key)
  return Data.mirrored[key or ""] ~= nil
end

-- step = 1..5 oder "Max"
function AuraSprites.Path(themeKey, style, shape, step)
  if step == "Max" then shape = Data.maxShape[shape] or shape end
  return FOLDER .. themeKey .. "\\" .. style .. "_" .. shape .. "_" .. step .. ".tga"
end

-- Dunkle Zwillingstextur (texture.shadow) unter dem Leuchten: Show/Hide der Leuchttextur schaltet sie mit (so auch
-- jeder Aufrufer, der nur texture:SetShown nutzt), das Pulsieren übernimmt AlertEffects.Pulse über texture.shadow.
local function addShadow(texture, parent)
  local shadow = parent:CreateTexture(nil, "ARTWORK", nil, -1)  -- Unterebene -1: unter jedem Leuchten der Ebene
  shadow:SetBlendMode("BLEND")
  shadow:SetVertexColor(0, 0, 0, SHADOW_ALPHA)
  texture.shadow = shadow
  local show, hide = texture.Show, texture.Hide
  texture.Show = function(self) show(self); shadow:Show() end
  texture.Hide = function(self) hide(self); shadow:Hide() end
  texture.SetShown = function(self, shown) if shown then self:Show() else self:Hide() end end
end

-- Vorhandene Textur der Liste wiederverwenden (neu gestaltet) oder neu anlegen: so wächst ein Aufbau nie über das Maximum
local function take(textures, i, parent)
  local texture = textures[i]
  if not texture then
    texture = parent:CreateTexture(nil, "ARTWORK")
    texture:SetBlendMode("ADD")
    addShadow(texture, parent)
    textures[i] = texture
  end
  texture:ClearAllPoints()
  texture:Show()
  return texture
end

-- Texturen einer Stufe (step = 1..5 oder "Max") als Kinder von parent (ANCHOR_SIZE groß); liefert die Liste und die
-- Anzahl benutzter Texturen. Mit textures (Ergebnis eines früheren Aufrufs) werden dessen Texturen neu gestaltet,
-- überzählige versteckt.
function AuraSprites.Compose(parent, themeKey, style, shape, step, textures)
  textures = textures or {}
  local x, y, width, height = unpack(Data.pieces[themeKey][style][shape][step == "Max" and MAX_STEP or step])
  local path = AuraSprites.Path(themeKey, style, shape, step)
  local count = Data.mirrored[shape] and 2 or 1
  for i = 1, count do
    local texture = take(textures, i, parent)
    texture:SetTexture(path)
    texture:SetSize(width, height)
    local left = i == 1 and x or ANCHOR_SIZE - x - width  -- zweite Textur: an der senkrechten Mitte gespiegelt
    texture:SetPoint("TOPLEFT", parent, "TOPLEFT", left, -y)
    local u0, u1 = 0, 1
    if i == 2 then u0, u1 = 1, 0 end
    texture:SetTexCoord(u0, u1, 0, 1)
    local shadow = texture.shadow
    shadow:SetTexture(path)
    shadow:SetTexCoord(u0, u1, 0, 1)
    shadow:ClearAllPoints()
    shadow:SetAllPoints(texture)
  end
  for i = count + 1, #textures do textures[i]:Hide() end
  return textures, count
end
end)
