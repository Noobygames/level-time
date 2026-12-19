-- Layout "table" (Tabelle, Standard; Vorlage docs/clickdummy/project/MainV2.dc.html):
--   Reiter links mit Trennlinie, darunter der Kopfblock: Spielzeit als einzige Hero-Zahl links, rechts "Level-Up in"
--   (die Zeile ROW_LEVEL_ETA, falls eingeschaltet), darunter der XP-Balken mit XP und Prozent. Danach die Zeilen in
--   Gruppen (Erfahrung, Kampf, ...) mit Abschnittskopf und Trennlinie, Bezeichnung links, Wert rechtsbündig.
-- Die Zeilen bleiben je Zeilenplatz im Modell (el.rows[i] gehört zu model.rows[i]); nur die Anordnung folgt den Gruppen.
-- Maße: DESIGN.md (Fenster klein 340 breit, Padding 16 x 12, Gruppenabstand 16, Zeilenabstand 4).
local _, ns = ...

local Layouts = ns.WindowLayouts
local WindowModel = ns.WindowModel
local Widgets = ns.Widgets
local Theme = ns.Theme
local Parts = Layouts.Parts

local WIDTH = 340             -- Fenster klein
local ROW_HEIGHT = 20         -- Zeile: Schrift 12 plus Luft
local HEADER_HEIGHT = 16      -- Abschnittskopf, Schrift 12
local RULE_HEIGHT = Parts.RULE_HEIGHT
local HERO_GAP = Widgets.SECTION_GAP       -- Reiter, Kopfblock und Gruppen
local setText = ns.WindowElements.SetText
local fontSize = Layouts.FontSize

local layout = { label = "LAYOUT_TABLE", secretSafe = true, source = WindowModel.VISIBLE }

-- Anordnung: { { header = Gruppen-Schlüssel }, { index = Zeilenplatz } ... }; Gruppen in der Reihenfolge ihres ersten
-- Auftretens, Zeilen darin in der eingestellten Reihenfolge. hero = Platz der Zeile "Level-Up in" (steht im Kopfblock).
-- Gemerkt je Modellstruktur (Build und Render lesen dieselbe Liste).
local function plan(el, model)
  if el.tablePlanFor == model.structure then return el.tablePlan, el.tableHero end
  local groups, order = {}, {}
  local hero = Parts.HeroIndex(model)
  for index, row in ipairs(model.rows) do
    if index ~= hero then
      local key = row.group or false
      if not groups[key] then
        groups[key] = {}
        table.insert(order, key)
      end
      table.insert(groups[key], index)
    end
  end
  local list = {}
  for _, key in ipairs(order) do
    if key then table.insert(list, { header = key }) end
    for _, index in ipairs(groups[key]) do table.insert(list, { index = index }) end
  end
  el.tablePlanFor, el.tablePlan, el.tableHero = model.structure, list, hero
  return list, hero
end

function layout.Build(el, model)
  local list, hero = plan(el, model)
  local window = el.window
  local padX, padY = Widgets.WINDOW_PAD_X, Widgets.WINDOW_PAD_Y
  el:SetRowFonts(Theme.Font("label"), Theme.Font("small"))
  el.big:SetShown(false)
  el.sub:Hide()
  el:HideScopeButton()
  el.fields[1]:Hide()
  el.fields[2]:Hide()
  el.fields[3]:Hide()

  local y = Parts.PlaceTabs(el, padY)
  Parts.StyleTime(el, el.time)
  y = y + Parts.PlaceHero(el, model, el.time, hero, y)
  y = Parts.PlaceXpBlock(el, model, y)

  -- Gruppen: Kopf mit Trennlinie, darunter die Zeilen
  local headers = 0
  for _, entry in ipairs(list) do
    if entry.header then
      headers = headers + 1
      y = y + HERO_GAP
      local header = el:Header(headers)
      header.label:ClearAllPoints()
      header.label:SetPoint("TOPLEFT", window, "TOPLEFT", padX, -y)
      header.label:SetText(ns.L[entry.header])
      header.label:SetTextColor(Theme.RGB("labelText"))
      header.label:Show()
      el:PaintRule(header.rule)
      header.rule:ClearAllPoints()
      header.rule:SetPoint("TOPLEFT", window, "TOPLEFT", padX, -(y + HEADER_HEIGHT))
      header.rule:SetPoint("TOPRIGHT", window, "TOPRIGHT", -padX, -(y + HEADER_HEIGHT))
      header.rule:SetHeight(RULE_HEIGHT)
      y = y + HEADER_HEIGHT + RULE_HEIGHT + Widgets.LINE_GAP
    else
      local data = model.rows[entry.index]
      local row = el:Row(entry.index)
      Layouts.ReserveWidth(row.value, data)
      el:SetRowLabelColor(row, "textSecondary")
      local offset = (ROW_HEIGHT - fontSize(row.label)) / 2
      row.label:ClearAllPoints()
      row.label:SetPoint("TOPLEFT", window, "TOPLEFT", padX, -(y + offset))
      row.label:SetJustifyH("LEFT")
      row.label:Show()
      row.value:ClearAllPoints()
      row.value:SetPoint("TOPRIGHT", window, "TOPRIGHT", -padX, -(y + offset))
      row.value:SetJustifyH("RIGHT")
      row.value:Show()
      el:SetHoverData(row.hover, data)
      y = y + ROW_HEIGHT
    end
  end
  el:HideHeadersFrom(headers + 1)
  -- Zeilenplätze ohne Platz in der Anordnung (Hero) bleiben, alle dahinter fallen weg
  for index = #model.rows + 1, #el.rows do
    local row = el.rows[index]
    row.label:Hide()
    row.value:Hide()
    row.hover:Hide()
  end
  return y + padY
end

function layout.Render(el, model)
  local changed = el:RenderTabs(model)
  changed = setText(el.time, model.time.text) or changed
  for index, data in ipairs(model.rows) do
    local row = el.rows[index]
    changed = setText(row.label, data.label) or changed
    changed = setText(row.value, data.value, data.secret) or changed
  end
  return Parts.RenderXpText(el, model) or changed
end

-- Breite: mindestens das kleine Fenster; Reiter, Kopfblock und jede Zeile müssen hineinpassen (Werte mit Beispielbreite)
function layout.Measure(el, model)
  local _, hero = plan(el, model)
  local padding = 2 * Widgets.WINDOW_PAD_X
  local width = math.max(WIDTH, Parts.TabsWidth(el) + padding, Parts.HeroWidth(el, el.time, hero) + padding)
  for index in ipairs(model.rows) do
    if index ~= hero then
      local row = el.rows[index]
      width = math.max(width, row.label:GetStringWidth() + Layouts.COLUMN_GAP + Layouts.ValueWidth(row.value) + padding)
    end
  end
  return width
end

Layouts.Register("table", layout, 1)
