-- Gemeinsamer Symbolrahmen der HUD-Leisten (Planung: docs/clickdummy/project/CooldownTimeHudV2.dc.html): quadratisch,
-- Zuschnitt gegen Blizzards Symbolrand, 1 px schwarzer Rand, darüber ein 1-px-Innenrand für "bereit" (gold) und
-- "fehlt" (rot). Gold heißt nur bereit, Rot nur fehlt. Kein Hintergrundkasten; Zahlen immer weiß mit festem Umriss.
CooldownTimeCore.Define("Assist/IconFrame", function(_, ns)

local IconFrame = {}
ns.IconFrame = IconFrame

local CROP_MIN, CROP_MAX = 0.08, 0.92  -- schneidet den Blizzard-Symbolrand ab
local EDGE = 1  -- px
local TIME_FONT_SIZE = { big = 14, small = 12 }  -- Restzeit je Symbolgröße (ab BIG_FROM)
local BIG_FROM = 32
local COUNT_FONT_SIZE = 12
local RING_EDGES = {  -- Kanten des Innenrings, je eine Kante innerhalb des schwarzen Rands
  { "TOPLEFT", "TOPRIGHT", 1, -1, -1, -1, true }, { "BOTTOMLEFT", "BOTTOMRIGHT", 1, 1, -1, 1, true },
  { "TOPLEFT", "BOTTOMLEFT", 1, -1, 1, 1, false }, { "TOPRIGHT", "BOTTOMRIGHT", -1, -1, -1, 1, false },
}
local DARKEN = 0.45  -- Helligkeit eines fehlenden Symbols (zusätzlich entsättigt)

-- Schwarzer Grund (= 1-px-Rand), Symbol 1 px eingerückt und zugeschnitten, Ring-Rahmen darüber (Ring unsichtbar)
function IconFrame.Build(button)
  local back = button:CreateTexture(nil, "BACKGROUND")
  back:SetAllPoints()
  back:SetColorTexture(0, 0, 0, 1)
  local icon = button:CreateTexture(nil, "ARTWORK")
  icon:SetPoint("TOPLEFT", EDGE, -EDGE)
  icon:SetPoint("BOTTOMRIGHT", -EDGE, EDGE)
  icon:SetTexCoord(CROP_MIN, CROP_MAX, CROP_MIN, CROP_MAX)
  local ring = CreateFrame("Frame", nil, button)
  ring:SetAllPoints()
  ring:SetFrameLevel(button:GetFrameLevel() + 3)  -- über Swipe, unter dem Text
  ring.edges = {}
  for index, spec in ipairs(RING_EDGES) do  -- { Ecke 1, Ecke 2, Vorzeichen x1, y1, x2, y2, horizontal }
    local edge = ring:CreateTexture(nil, "OVERLAY")
    edge:SetPoint(spec[1], spec[3] * EDGE, spec[4] * EDGE)
    edge:SetPoint(spec[2], spec[5] * EDGE, spec[6] * EDGE)
    if spec[7] then edge:SetHeight(EDGE) else edge:SetWidth(EDGE) end
    ring.edges[index] = edge
  end
  ring:Hide()
  return icon, ring
end

-- Ring in Farbe (Theme-Tabelle {r, g, b}) zeigen oder, ohne Farbe, ausblenden
function IconFrame.SetRing(ring, color)
  if not color then ring:Hide() return end
  for _, edge in ipairs(ring.edges) do edge:SetColorTexture(color[1], color[2], color[3], 1) end
  ring:SetAlpha(1)
  ring:Show()
end

-- Zustand "fehlt": entsättigt und abgedunkelt (der rote Ring kommt über SetRing)
function IconFrame.SetMissing(icon, missing)
  icon:SetDesaturated(missing)
  local shade = missing and DARKEN or 1
  icon:SetVertexColor(shade, shade, shade)
end

-- Zahlen: weiß mit festem Umriss; Restzeit in der Mitte, Stapel unten rechts
function IconFrame.StyleTexts(size, time, count)
  if time then
    time:SetFont((time:GetFont()), size >= BIG_FROM and TIME_FONT_SIZE.big or TIME_FONT_SIZE.small, "OUTLINE")
    time:SetTextColor(1, 1, 1)
    time:ClearAllPoints()
    time:SetPoint("CENTER")
  end
  if count then
    count:SetFont((count:GetFont()), COUNT_FONT_SIZE, "OUTLINE")
    count:SetTextColor(1, 1, 1)
    count:ClearAllPoints()
    count:SetPoint("BOTTOMRIGHT", -EDGE - 1, EDGE + 1)
  end
end
end)
