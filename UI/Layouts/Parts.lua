-- Bausteine des 5.0-Aufbaus, die sich die Layouts mit der Tabelle teilen (Vorlage docs/clickdummy/project/MainV2.dc.html):
-- Reiter links mit Trennlinie, Kopfblock (Spielzeit als einzige Hero-Zahl, rechts "Level-Up in"), XP-Balken 12 hoch mit
-- XP links und Prozent rechts darunter. Alle Maße gelten bei Skalierung 1 und kommen aus DESIGN.md.
local _, ns = ...

local Layouts = ns.WindowLayouts
local Widgets = ns.Widgets
local Theme = ns.Theme
local Format = ns.Format

local Parts = {
  XP_BAR_HEIGHT = 12,  -- Fortschrittsbalken mittel
  RULE_HEIGHT = 1,
  ETA_ROW = "ROW_LEVEL_ETA",
}
Layouts.Parts = Parts

local fontSize = Layouts.FontSize

-- Zeilenplatz der Zeile "Level-Up in" (steht im Kopfblock), nur während des Levelns; sonst nil
function Parts.HeroIndex(model)
  if not model.leveling then return nil end
  for index, row in ipairs(model.rows) do
    if row.key == Parts.ETA_ROW then return index end
  end
end

-- Text mit festem Abstand zum linken oder rechten Fensterrand (point = TOPLEFT/TOPRIGHT)
function Parts.PlaceText(fontString, point, y, inset)
  fontString:ClearAllPoints()
  fontString:SetPoint(point, fontString:GetParent(), point, inset, -y)
end

-- Reiter links ab Höhe y, Trennlinie darunter; gibt die Höhe darunter (mit Abstand) zurück
function Parts.PlaceTabs(el, y)
  local window = el.window
  local padX = Widgets.WINDOW_PAD_X
  local x = padX
  for _, tab in ipairs(el.tabs) do
    tab:ClearAllPoints()
    tab:SetPoint("TOPLEFT", window, "TOPLEFT", x, -y)
    tab:Show()
    x = x + tab:GetWidth()
  end
  local tabHeight = el.tabs[1]:GetHeight()
  el:PaintRule(el.tabRule)
  el.tabRule:ClearAllPoints()
  el.tabRule:SetPoint("TOPLEFT", window, "TOPLEFT", padX, -(y + tabHeight))
  el.tabRule:SetPoint("TOPRIGHT", window, "TOPRIGHT", -padX, -(y + tabHeight))
  el.tabRule:SetHeight(Parts.RULE_HEIGHT)
  return y + tabHeight + Parts.RULE_HEIGHT + Widgets.SECTION_GAP
end

-- Breite der Reiter nebeneinander
function Parts.TabsWidth(el)
  local width = 0
  for _, tab in ipairs(el.tabs) do width = width + tab:GetWidth() end
  return width
end

-- Kopfblock bei Höhe y: Zeit (time = el.time oder el.big) links, "Level-Up in" (Zeile hero) rechts, Wert über der
-- Bezeichnung; gibt die Höhe des Blocks zurück
function Parts.PlaceHero(el, model, time, hero, y)
  local window = el.window
  local padX = Widgets.WINDOW_PAD_X
  time:ClearAllPoints()
  time:SetPoint("TOPLEFT", window, "TOPLEFT", padX, -y)
  time:SetJustifyH("LEFT")
  time:Show()
  local height = fontSize(time)
  if hero then
    local row = el:Row(hero)
    el:SetRowLabelColor(row, "labelText")
    row.value:ClearAllPoints()
    row.value:SetPoint("TOPRIGHT", window, "TOPRIGHT", -padX, -y)
    row.value:SetJustifyH("RIGHT")
    row.label:ClearAllPoints()
    row.label:SetPoint("TOPRIGHT", row.value, "BOTTOMRIGHT", 0, -Widgets.LINE_GAP)
    row.label:SetJustifyH("RIGHT")
    row.label:Show()
    row.value:Show()
    Layouts.ReserveWidth(row.value, model.rows[hero])
    el:SetHoverData(row.hover, model.rows[hero])
    height = math.max(height, fontSize(row.value) + Widgets.LINE_GAP + fontSize(row.label))
  end
  return height
end

-- Breite des Kopfblocks: Zeit und "Level-Up in" nebeneinander
function Parts.HeroWidth(el, time, hero)
  local width = time:GetWidth()
  if hero then
    local row = el.rows[hero]
    width = width + Layouts.COLUMN_GAP + math.max(Layouts.ValueWidth(row.value), row.label:GetStringWidth())
  end
  return width
end

-- XP-Balken (12 hoch) bei Höhe y mit XP links und Prozent rechts darunter; gibt die Höhe darunter zurück.
-- Mit Abstand GROUP_GAP darüber; ohne Balken im Modell: Elemente versteckt, y unverändert.
function Parts.PlaceXpBlock(el, model, y)
  local padX = Widgets.WINDOW_PAD_X
  if not model.xpBar.shown then
    el.xpBar:SetShown(false)
    el.xpLeft:Hide()
    el.xpRight:Hide()
    return y
  end
  y = y + Widgets.GROUP_GAP
  local bar = el.xpBar
  bar:SetHeight(Parts.XP_BAR_HEIGHT)
  bar:Place(y, padX)
  bar:SetShown(true, model.xpBar.quests ~= nil)
  y = y + Parts.XP_BAR_HEIGHT + Widgets.LINE_GAP
  Parts.PlaceText(el.xpLeft, "TOPLEFT", y, padX)
  Parts.PlaceText(el.xpRight, "TOPRIGHT", y, -padX)
  el.xpLeft:Show()
  el.xpRight:Show()
  return y + fontSize(el.xpLeft)
end

-- Texte unter dem Balken; true, wenn sich einer geändert hat
function Parts.RenderXpText(el, model)
  local bar = model.xpBar
  if not (bar.shown and bar.max and bar.max > 0) then return false end
  local setText = ns.WindowElements.SetText
  local changed = setText(el.xpLeft, string.format("%s / %s", Format.Number(bar.xp), Format.Number(bar.max)))
  return setText(el.xpRight, string.format("%d%%", math.floor(100 * bar.xp / bar.max))) or changed
end

-- Zeit als Hero-Zahl (Schrift "number", feste Breite); outlined = Konturschrift
function Parts.StyleTime(el, time, outlined)
  time:SetFontObject(Theme.Font("number", outlined))
  Layouts.FixTimeWidth(time, el.dayDigits)
end
