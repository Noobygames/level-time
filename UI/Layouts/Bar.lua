-- Layout "bar" (Info-Leiste, /lt bar): Reiter, Zeit und Zeilen an der Mittellinie einer Zeile aneinandergereiht,
-- jeder Eintrag am rechten Rand des vorigen; Bezeichnungen in Kurzform. Die Leiste ist höchstens 60 % der
-- Bildschirmbreite breit, was nicht mehr passt, steht in einer weiteren Zeile. Der XP-Balken liegt darunter über die
-- ganze Breite. Jeder Wert hat einen festen Platz (el.barSlots[Zeile], mindestens sein Beispiel aus StatLines.lua), an
-- dem die nächste Bezeichnung hängt: wechselnde Werte verschieben nichts. Ein längerer Wert vergrößert seinen Platz.
local _, ns = ...
local Layouts = ns.WindowLayouts
local WindowModel = ns.WindowModel
local Theme = ns.Theme

local PADDING_X = 8      -- Rand links und rechts
local ITEM_GAP = 12      -- Abstand zwischen zwei Einträgen
local LABEL_GAP = 4      -- Abstand zwischen Bezeichnung und Wert
local MAX_SCREEN_SHARE = 0.6  -- höchste Breite als Anteil der Bildschirmbreite, danach Umbruch in eine weitere Zeile
local setText = ns.WindowElements.SetText
local fontSize = Layouts.FontSize

local layout = { label = "LAYOUT_BAR", source = WindowModel.VISIBLE }

-- Höchste Breite im Maß des Fensters (bei Skalierung 1); unbekannte Bildschirmbreite = kein Umbruch
local function maxWidth(el)
  local screen = UIParent:GetWidth()
  if not screen or screen <= 0 then return math.huge end
  return MAX_SCREEN_SHARE * screen / (el.window:GetScale() or 1)
end

function layout.Build(el, model)
  el:SetRowFonts(Theme.Font("label"), Theme.Font("small"))
  el.time:SetFontObject(Theme.Font("number"))
  el.time:SetJustifyH("LEFT")
  Layouts.FixTimeWidth(el.time, el.dayDigits)
  el:RenderTabs(model)  -- Breiten der Reiter und Bezeichnungen sind für den Umbruch schon jetzt nötig
  local lineHeight = fontSize(el.time)
  local limit = maxWidth(el)
  local line, lineWidth = 0, PADDING_X
  local previous, previousSlot
  el.barSlots, el.barLines = {}, {}

  local function centerY()
    return -(Layouts.PADDING_Y + lineHeight / 2 + line * (lineHeight + Layouts.LINE_GAP))
  end

  -- slot: fester Platz des Elements; ohne slot hängt das nächste am rechten Rand des Texts; newLine: Zeilenanfang
  local function chain(element, gap, slot, newLine)
    element:ClearAllPoints()
    if newLine or not previous then
      element:SetPoint("LEFT", el.window, "TOPLEFT", PADDING_X, centerY())
    elseif previousSlot then
      element:SetPoint("LEFT", previous, "LEFT", previousSlot + gap, 0)
    else
      element:SetPoint("LEFT", previous, "RIGHT", gap, 0)
    end
    element:Show()
    previous, previousSlot = element, slot
  end

  for index, tab in ipairs(el.tabs) do
    chain(tab, index > 1 and ITEM_GAP or nil)
    lineWidth = lineWidth + tab:GetWidth() + ITEM_GAP
  end
  chain(el.time, ITEM_GAP)
  lineWidth = lineWidth + el.time:GetWidth()
  for index in ipairs(model.rows) do
    local row = el:Row(index)
    row.value:SetJustifyH("LEFT")
    setText(row.label, model.rows[index].shortLabel)
    el.barSlots[index] = Layouts.ReserveWidth(row.value, model.rows[index])
    local itemWidth = row.label:GetStringWidth() + LABEL_GAP + el.barSlots[index]
    local newLine = lineWidth + ITEM_GAP + itemWidth + PADDING_X > limit
    if newLine then
      line, lineWidth = line + 1, PADDING_X + itemWidth
    else
      lineWidth = lineWidth + ITEM_GAP + itemWidth
    end
    el.barLines[index] = line
    chain(row.label, ITEM_GAP, nil, newLine)
    chain(row.value, LABEL_GAP, el.barSlots[index])
    el:SetHoverData(row.hover, model.rows[index])
  end
  el:HideRowsFrom(#model.rows + 1)

  local barsHeight = (line + 1) * lineHeight + line * Layouts.LINE_GAP
  local y = Layouts.PlaceXpBar(el, model, Layouts.PADDING_Y + barsHeight + Layouts.TABLE_GAP, PADDING_X)
  return y - Layouts.TABLE_GAP + Layouts.PADDING_Y
end

function layout.Render(el, model)
  local changed = el:RenderTabs(model)
  changed = setText(el.time, model.time.text) or changed
  for index, data in ipairs(model.rows) do
    local row = el.rows[index]
    changed = setText(row.label, data.shortLabel) or changed
    changed = setText(row.value, data.value, data.secret) or changed
    local width = math.ceil(row.value:GetStringWidth())
    if width > el.barSlots[index] then  -- Platz wächst; die nächste Bezeichnung derselben Zeile rückt einmal nach
      el.barSlots[index] = width
      local nextRow = index < #model.rows and el.rows[index + 1]
      if nextRow and el.barLines[index + 1] == el.barLines[index] then
        nextRow.label:ClearAllPoints()
        nextRow.label:SetPoint("LEFT", row.value, "LEFT", width + ITEM_GAP, 0)
      end
    end
  end
  return changed
end

-- Breite der breitesten Zeile: Reiter, Zeit und die Einträge, die in ihr stehen
function layout.Measure(el, model)
  local first = 2 * PADDING_X + el.time:GetWidth()
  for _, tab in ipairs(el.tabs) do first = first + tab:GetWidth() + ITEM_GAP end
  local widths = { [0] = first }
  for index in ipairs(model.rows) do
    local row = el.rows[index]
    local line = el.barLines[index]
    local item = row.label:GetStringWidth() + LABEL_GAP + el.barSlots[index]
    if widths[line] then
      widths[line] = widths[line] + ITEM_GAP + item
    else
      widths[line] = 2 * PADDING_X + item
    end
  end
  local width = 0
  for _, lineWidth in pairs(widths) do width = math.max(width, lineWidth) end
  return width
end

Layouts.Register("bar", layout)
