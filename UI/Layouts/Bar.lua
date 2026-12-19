-- Layout "bar" (Info-Leiste, /lt bar): Reiter, Zeit (Hero-Zahl) und die Zeilen als Einträge "Bezeichnung Wert"
-- (Kurzform, Bezeichnungsgrün) nebeneinander, alles an der Mittellinie der Zeile (Reiter vorne in der ersten Zeile,
-- ohne Trennlinie): eine Zeile ist nur so hoch wie das höchste Element. Die Leiste ist höchstens 60 % der
-- Bildschirmbreite breit, was nicht mehr passt, steht in einer weiteren Zeile. Der XP-Balken liegt darunter über die
-- ganze Breite. Jeder Eintrag hat einen festen Platz (el.barSlots[Zeile] = Bezeichnung + Abstand + mindestens das
-- Beispiel des Werts aus StatLines.lua), an dem der nächste hängt: wechselnde Werte verschieben nichts. Ein längerer
-- Wert vergrößert ihn.
local _, ns = ...
local Layouts = ns.WindowLayouts
local WindowModel = ns.WindowModel
local Theme = ns.Theme
local Parts = Layouts.Parts

local ITEM_GAP = 16      -- Abstand zwischen zwei Einträgen
local LABEL_GAP = 4      -- Abstand Bezeichnung -> Wert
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
  el.sub:Hide()
  el:HideScopeButton()
  el.big:SetShown(false)
  Parts.StyleTime(el, el.time)
  el:RenderTabs(model)  -- Breiten der Reiter und Bezeichnungen sind für den Umbruch schon jetzt nötig
  el.tabRule:Hide()
  local top = Layouts.PADDING_Y
  local lineHeight = math.max(fontSize(el.time), el.tabs[1]:GetHeight())
  for index in ipairs(model.rows) do
    local row = el:Row(index)
    lineHeight = math.max(lineHeight, fontSize(row.value), fontSize(row.label))
  end
  local limit = maxWidth(el)
  local padX = Layouts.PADDING_X
  local line, lineWidth = 0, padX
  local previous, previousSlot
  el.barSlots, el.barLines, el.barValueX = {}, {}, {}

  -- head: linkes Element des Eintrags (Zeit oder Bezeichnung) an der Mittellinie der Zeile; der nächste Eintrag hängt
  -- mit festem Abstand am Platz davor
  local function chain(head, slot, newLine, gap)
    head:ClearAllPoints()
    if newLine or not previous then
      local middle = top + line * (lineHeight + Layouts.LINE_GAP) + lineHeight / 2
      head:SetPoint("LEFT", el.window, "TOPLEFT", padX, -middle)
    else
      head:SetPoint("LEFT", previous, "LEFT", previousSlot + (gap or ITEM_GAP), 0)
    end
    head:Show()
    previous, previousSlot = head, slot
  end

  for index, tab in ipairs(el.tabs) do chain(tab, tab:GetWidth(), false, index > 1 and 0 or nil) end  -- Reiter aneinander
  el.time:SetJustifyH("LEFT")
  chain(el.time, el.time:GetWidth())
  lineWidth = lineWidth + Parts.TabsWidth(el) + ITEM_GAP + el.time:GetWidth()
  for index in ipairs(model.rows) do
    local row = el:Row(index)
    el:SetRowLabelColor(row, "labelText")
    setText(row.label, model.rows[index].shortLabel)
    row.label:SetJustifyH("LEFT")
    local valueX = math.ceil(row.label:GetStringWidth()) + LABEL_GAP
    local slot = valueX + Layouts.ReserveWidth(row.value, model.rows[index])
    el.barSlots[index], el.barValueX[index] = slot, valueX
    local newLine = lineWidth + ITEM_GAP + slot + padX > limit
    if newLine then
      line, lineWidth = line + 1, padX + slot
    else
      lineWidth = lineWidth + ITEM_GAP + slot
    end
    el.barLines[index] = line
    chain(row.label, slot, newLine)
    row.value:ClearAllPoints()
    row.value:SetPoint("LEFT", row.label, "LEFT", valueX, 0)
    row.value:SetJustifyH("LEFT")
    row.value:Show()
    row.hover:ClearAllPoints()  -- Mausfläche über den ganzen Eintrag
    row.hover:SetPoint("LEFT", row.label, "LEFT")
    row.hover:SetSize(slot, lineHeight)
    row.hoverCustom = true
    el:SetHoverData(row.hover, model.rows[index])
  end
  el:HideRowsFrom(#model.rows + 1)

  local barsHeight = (line + 1) * lineHeight + line * Layouts.LINE_GAP
  local y = Layouts.PlaceXpBar(el, model, top + barsHeight + Layouts.TABLE_GAP, padX)
  return y - Layouts.TABLE_GAP + Layouts.PADDING_Y
end

function layout.Render(el, model)
  local changed = el:RenderTabs(model)
  changed = setText(el.time, model.time.text) or changed
  for index, data in ipairs(model.rows) do
    local row = el.rows[index]
    changed = setText(row.label, data.shortLabel) or changed
    changed = setText(row.value, data.value, data.secret) or changed
    local width = el.barValueX[index] + math.ceil(row.value:GetStringWidth())
    if width > el.barSlots[index] then  -- Platz wächst; der nächste Eintrag derselben Zeile rückt einmal nach
      el.barSlots[index] = width
      row.hover:SetWidth(width)
      local nextRow = index < #model.rows and el.rows[index + 1]
      if nextRow and el.barLines[index + 1] == el.barLines[index] then
        nextRow.label:ClearAllPoints()
        nextRow.label:SetPoint("LEFT", row.label, "LEFT", width + ITEM_GAP, 0)
      end
    end
  end
  return changed
end

-- Breite der breitesten Zeile: Reiter und Zeit in der ersten, dazu die Einträge, die in ihr stehen
function layout.Measure(el, model)
  local padding = 2 * Layouts.PADDING_X
  local widths = { [0] = padding + Parts.TabsWidth(el) + ITEM_GAP + el.time:GetWidth() }
  for index in ipairs(model.rows) do
    local line = el.barLines[index]
    if widths[line] then
      widths[line] = widths[line] + ITEM_GAP + el.barSlots[index]
    else
      widths[line] = padding + el.barSlots[index]
    end
  end
  local width = 0
  for _, lineWidth in pairs(widths) do width = math.max(width, lineWidth) end
  return width
end

Layouts.Register("bar", layout)
