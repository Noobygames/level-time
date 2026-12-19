-- Familie der Zeilen-Layouts "compact" und "text" im Aufbau der Tabelle (Parts.lua): Kopfblock mit der Zeit als
-- Hero-Zahl links und "Level-Up in" rechts, darunter die Zeilen mit Bezeichnung links und Wert rechts.
local _, ns = ...

local Layouts = ns.WindowLayouts
local WindowModel = ns.WindowModel
local Theme = ns.Theme
local Parts = Layouts.Parts
local fontSize = Layouts.FontSize
local setText = ns.WindowElements.SetText

---------------------------------------------------------------------------
-- Zeilen-Layouts: Zeit oben, darunter Zeilen (Bezeichnung links, Wert rechts oder direkt dahinter)
--   options = { label, source, tabs, xpBar, rowHeight, labelColor (Theme-Name), outlined, short, minWidth, background, labels(db),
--               scopeLine (ohne Reiter: kleine Zeile mit dem Bereich über der Zeit, "Level 25"/"Session"; UX W7;
--               ein Klick darauf schaltet den Bereich weiter), bigTime(db) (Zeit in großer Schrift) }
---------------------------------------------------------------------------
function Layouts.Stack(options)
  local layout = { label = options.label, source = options.source, background = options.background,
    secretSafe = options.secretSafe }
  local function labelsShown(db) return not options.labels or options.labels(db) end
  -- Bereichszeile nur, wo Bezeichnungen gezeigt werden (Layout "text" ohne Bezeichnungen bleibt reine Zahl)
  local function scopeShown(db) return options.scopeLine and labelsShown(db) end
  local function bigTimeShown(db) return options.bigTime and options.bigTime(db) end
  -- Zeit in normaler oder großer Schrift: das jeweils andere Element bleibt versteckt
  local function timeElement(el, db) return bigTimeShown(db) and el.big or el.time end

  function layout.Build(el, model, db)
    local outlined = options.outlined
    el:SetRowFonts(Theme.Font("label", outlined), Theme.Font("small", outlined))
    local time = timeElement(el, db)
    el.time:SetShown(false)
    el.big:SetShown(false)
    if time == el.time then Parts.StyleTime(el, time, outlined) else Layouts.FixTimeWidth(time, el.dayDigits) end
    local labels = labelsShown(db)
    local hero = labels and Parts.HeroIndex(model) or nil  -- ohne Bezeichnungen bleibt "Level-Up in" eine Zeile

    local y = Layouts.PADDING_Y
    if options.tabs then y = y + Layouts.PlaceTabsCentered(el, y) end
    if scopeShown(db) then
      el.sub:SetFontObject(Theme.Font("small", outlined))
      el.sub:SetJustifyH("LEFT")
      el.sub:ClearAllPoints()
      el.sub:SetPoint("TOPLEFT", el.window, "TOPLEFT", Layouts.PADDING_X, -y)
      el.sub:Show()
      el:PlaceScopeButton(el.sub)
      y = y + fontSize(el.sub) + Layouts.LINE_GAP
    else
      el.sub:Hide()
      el:HideScopeButton()
    end
    y = y + Parts.PlaceHero(el, model, time, hero, y) + Layouts.TABLE_GAP
    if options.xpBar then
      y = Layouts.PlaceXpBar(el, model, y, Layouts.PADDING_X)
    else
      el.xpBar:SetShown(false)
    end

    for index in ipairs(model.rows) do
      if index ~= hero then
        local row = el:Row(index)
        Layouts.ReserveWidth(row.value, model.rows[index])
        local offset = (options.rowHeight - fontSize(row.label)) / 2
        row.label:ClearAllPoints()
        row.label:SetPoint("TOPLEFT", el.window, "TOPLEFT", Layouts.PADDING_X, -(y + offset))
        row.label:SetJustifyH("LEFT")
        row.label:SetShown(labels)
        el:SetRowLabelColor(row, options.labelColor)
        row.value:ClearAllPoints()
        if labels then  -- Wert rechtsbündig, ohne Bezeichnungen (nur Zahlen) linksbündig
          row.value:SetPoint("TOPRIGHT", el.window, "TOPRIGHT", -Layouts.PADDING_X, -(y + offset))
          row.value:SetJustifyH("RIGHT")
        else
          row.value:SetPoint("TOPLEFT", el.window, "TOPLEFT", Layouts.PADDING_X, -(y + offset))
          row.value:SetJustifyH("LEFT")
        end
        row.value:Show()
        el:SetHoverData(row.hover, model.rows[index])
        y = y + options.rowHeight
      end
    end
    el:HideRowsFrom(#model.rows + 1)
    return y + Layouts.PADDING_Y
  end

  function layout.Render(el, model, db)
    local changed = options.tabs and el:RenderTabs(model) or false
    if scopeShown(db) then changed = setText(el.sub, model.scopeText or "") or changed end
    changed = setText(timeElement(el, db), model.time.text) or changed
    for index, data in ipairs(model.rows) do
      local row = el.rows[index]
      changed = setText(row.label, options.short and data.shortLabel or data.label) or changed
      changed = setText(row.value, data.value, data.secret) or changed
    end
    return changed
  end

  function layout.Measure(el, model, db)
    local padding = 2 * Layouts.PADDING_X
    local labels = labelsShown(db)
    local hero = labels and Parts.HeroIndex(model) or nil
    local width = math.max(options.minWidth or 0, Parts.HeroWidth(el, timeElement(el, db), hero) + padding)
    if options.tabs then width = math.max(width, Layouts.CenteredTabsWidth(el)) end
    if scopeShown(db) then width = math.max(width, el.sub:GetStringWidth() + padding) end
    for index in ipairs(model.rows) do
      if index ~= hero then
        local row = el.rows[index]
        local labelWidth = labels and (row.label:GetStringWidth() + Layouts.COLUMN_GAP) or 0
        width = math.max(width, labelWidth + Layouts.ValueWidth(row.value) + padding)
      end
    end
    return width
  end

  return layout
end

local MIN_WIDTH = 240         -- Kompakt: schmal, Fenster 240 breit
local TEXT_MIN_WIDTH = 240
local COMPACT_ROW_HEIGHT = 16
local ROW_HEIGHT = 20         -- wie die Tabelle

-- Kompakt: Bereich (Klick schaltet weiter), Zeit (mit bigTime groß, wie eine Uhr), XP-Balken und die ersten drei
-- eingeschalteten Werte, ohne Reiter
Layouts.Register("compact", Layouts.Stack({
  label = "LAYOUT_COMPACT", secretSafe = true, source = WindowModel.CHOSEN, xpBar = true, minWidth = MIN_WIDTH, scopeLine = true,
  rowHeight = COMPACT_ROW_HEIGHT, labelColor = "labelText",
  bigTime = function(db) return db.bigTime end,
}))

-- Nur Text (OBS): ohne Grund und Rand, Schrift mit Kontur, Bezeichnungen (Kurzform) abschaltbar (textLabels)
Layouts.Register("text", Layouts.Stack({
  label = "LAYOUT_TEXT", secretSafe = true, source = WindowModel.VISIBLE, outlined = true, short = true,
  rowHeight = ROW_HEIGHT, labelColor = "textSecondary", minWidth = TEXT_MIN_WIDTH,
  background = false, labels = function(db) return db.textLabels end, scopeLine = true,
}))

