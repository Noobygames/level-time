-- Tabellen-Ansicht für Fenster mit Reitern (z.B. die Historie): Suchfeld, sortierbare Kopfzeile,
-- Zeilen mit Lazy Load, Summenzeile, CSV-Export und optionale Buttons.
-- Lazy Load: Es gibt nur so viele Zeilen-Widgets, wie sichtbar sind; beim Scrollen (Mausrad oder
-- Leiste) werden sie mit den passenden Einträgen neu gefüllt. So bleiben auch tausende Einträge flüssig.
-- Spalten: header = Locale-Key, value(record) = Zellentext, width, align = "LEFT" für Text
-- (Standard: erste Spalte links, Zahlen rechts), sort(record) = Sortierschlüssel, wenn der Zellentext
-- formatiert ist (Dauer, Gold, Datum); sonst wird nach value sortiert. volatile = true: Wert kann sich ohne neuen
-- Eintrag ändern (nur für appendOnly wichtig, siehe TableOrder.lua). Reihenfolge, Filter: TableOrder.lua.
-- tip = Locale-Key optional: erklärt die Spalte im Tooltip des Kopfes; ohne tip gilt <header>_TIP, wenn es den Text
-- gibt (eine Erklärung je Spaltenkopf, in allen Tabellen gleich), sonst zeigt er den Sortier-Hinweis.
-- Spaltenwahl: hat die Ansicht mehr als DEFAULT_VISIBLE_COLUMNS Spalten, zeigt sie zunächst nur defaultColumns (Liste
-- der Kopf-Keys, sonst die ersten); der Knopf "Spalten" schaltet die übrigen zu (gespeichert je Tab in
-- ns.db.tableColumns[tab][header]). Die erste Spalte (Name, Level) bleibt immer sichtbar. presets = { { label =
-- Locale-Key, columns = { Kopf-Keys } }, ... }: Spalten-Vorlagen als Chips links in der Werkzeugzeile, ein Klick setzt die
-- sichtbaren Spalten; die erste Vorlage ist der Standard. Es gibt kein waagerechtes Scrollen: die sichtbaren Spalten
-- füllen die Breite (layout.fill).
-- Werkzeugzeile oben: Vorlagen und weitere Buttons links (so breit wie ihr Text), "?" (help) und Suchfeld rechts; reicht
-- der Platz nicht (lange Sprachen, viele Buttons), wird das Suchfeld schmaler und rutscht notfalls in eine zweite Zeile.
-- Unten rechts (sekundär): Spalten und Export.
LevelTimerCore.Define("TableView", function(_, ns)
  -- Spaltenwahl der Tabellen: [Tab][Spaltenkopf-Key] = sichtbar (Database.lua bereinigt gespeicherte Werte)
  ns.RegisterDefaults({ settings = { tableColumns = {} } })

  local Widgets = ns.Widgets
  local Format = ns.Format
  local Theme = ns.Theme

  local TableView = {}
  ns.TableView = TableView

  local DEFAULT_ROW_HEIGHT = 16  -- layout.rowHeight überschreibt (Historie: größer)
  local CELL_GAP = 6
  local SCROLLBAR_GAP = 6
  local REFRESH_SECONDS = 5  -- so oft werden Zeilen ohne erkennbare Änderung spätestens neu aufgebaut
  local WHEEL_STEP = 3  -- Zeilen pro Mausrad-Raste
  local WHITE = ns.Theme.COLORS.text
  local LEFT, RIGHT = "LEFT", "RIGHT"
  local TOOLBAR_HEIGHT = 22     -- Zeile mit dem Suchfeld über der Tabelle
  local HINT_LINE_HEIGHT = 12  -- je Zeile des Hinweises unter der Summenzeile (sonst überdeckt er die Summen)
  local MAX_HINT_LINES = 3     -- längere Hinweise bricht der Hinweis um, darüber hinaus wird er abgeschnitten
  local FILTER_WIDTH = 150
  local FILTER_MIN_WIDTH = 90    -- schmaler wird das Suchfeld nicht, dann bekommt es eine eigene Zeile
  local FILTER_HEIGHT = 18
  local FILTER_LABEL_GAP = 8     -- Abstand "Filter" zum Feld (InputBoxTemplate zeichnet seinen Rand links außerhalb)
  local TOOLBAR_GAP = 6          -- Abstand zwischen den Buttons und zwischen Buttons und "Filter"
  local BOTTOM_BAR_HEIGHT = 24    -- Zeile unter der Tabelle: Spalten und Export rechts
  TableView.BOTTOM_BAR_HEIGHT = BOTTOM_BAR_HEIGHT
  local HELP_ROOM = 22           -- Platz des "?" links von "Filter"
  local EXPORT_BUTTON_WIDTH = 70
  local COLUMNS_BUTTON_WIDTH = 70
  local DEFAULT_VISIBLE_COLUMNS = 8
  local MAX_KPIS = 5              -- Kennzahlen der Ansicht (frame:Kpis)
  local EXTRA_BUTTON_WIDTH = 90   -- weitere Buttons der Ansicht (definition.buttons), Mindestbreite
  -- Vor dem Text: bei schmalen Spalten wird das Ende abgeschnitten, die Richtung bleibt so sichtbar
  local SORT_DESCENDING = "v "
  local SORT_ASCENDING = "^ "

  ---------------------------------------------------------------------------
  -- Tabelle mit fester Zeilenzahl (Lazy Load)
  ---------------------------------------------------------------------------
  local function tableWidth(columns)
    local width = 0
    for _, column in ipairs(columns) do
      width = width + column.width
    end
    return width
  end

  local function createRow(parent, columns, fontObject, rowHeight)
    local row = CreateFrame("Frame", nil, parent)
    row:SetSize(tableWidth(columns), rowHeight)
    row.cells = {}
    local x = 0
    for i, column in ipairs(columns) do
      local cell = row:CreateFontString(nil, "OVERLAY", fontObject)
      cell:SetPoint("LEFT", x, 0)
      cell:SetWidth(column.width - CELL_GAP)
      cell:SetJustifyH(column.align or (i == 1 and LEFT or RIGHT))
      cell:SetWordWrap(false)
      row.cells[i] = cell
      x = x + column.width
    end
    return row
  end

  -- Spaltenbreiten aus den Kopftexten der gewählten Sprache (UX 203): jede Spalte mindestens so breit wie ihr Kopf samt
  -- Sortierzeichen; was zusätzlich gebraucht wird, geben die Spalten mit Spielraum über ihrem Kopf anteilig ab, damit
  -- die Tabelle ihre Gesamtbreite behält. Reicht der Spielraum nicht und die Tabelle würde breiter als maxTotal (Platz
  -- links der Bildlaufleiste), geben die gewachsenen Spalten das Zuviel anteilig wieder ab; ihr Kopf wird dann
  -- abgeschnitten (voller Text im Tooltip). Rückgabe: Breite je Spalte
  local SORT_MARKER_WIDTH = 10  -- Platz für "v "/"^ " vor dem Kopf

  -- Zuviel über maxTotal (mindestens die festgelegte Gesamtbreite) von den Spalten nehmen, die gewachsen sind
  local function capWidths(columns, widths, maxTotal)
    local sum, grown = 0, 0
    for i, column in ipairs(columns) do
      sum = sum + widths[i]
      grown = grown + math.max(0, widths[i] - column.width)
    end
    local excess = sum - math.max(maxTotal, tableWidth(columns))  -- nie schmaler als festgelegt
    if excess <= 0 or grown <= 0 then return widths end
    local share = math.min(1, excess / grown)
    for i, column in ipairs(columns) do
      local growth = math.max(0, widths[i] - column.width)
      widths[i] = widths[i] - math.ceil(growth * share)
    end
    return widths
  end

  local function fittedWidths(columns, headerCells, maxTotal)
    local widths, needs, total, extra = {}, {}, 0, 0
    for i, column in ipairs(columns) do
      local need = math.ceil(headerCells[i]:GetStringWidth() or 0) + CELL_GAP + SORT_MARKER_WIDTH
      needs[i] = need
      widths[i] = math.max(column.width, need)
      extra = extra + widths[i] - column.width
      total = total + column.width
    end
    if extra <= 0 then return widths end
    local slack = 0
    for i in ipairs(columns) do slack = slack + math.max(0, widths[i] - needs[i]) end
    local share = slack > 0 and math.min(1, extra / slack) or 0
    local roomiest, sum = nil, 0
    for i in ipairs(columns) do
      local spare = math.max(0, widths[i] - needs[i])
      widths[i] = widths[i] - math.floor(spare * share)
      sum = sum + widths[i]
      if not roomiest or widths[i] - needs[i] > widths[roomiest] - needs[roomiest] then roomiest = i end
    end
    -- Rundungsrest nimmt die Spalte mit dem meisten Spielraum
    local overshoot = sum - total
    if overshoot > 0 and widths[roomiest] - overshoot >= needs[roomiest] then
      widths[roomiest] = widths[roomiest] - overshoot
    end
    return capWidths(columns, widths, maxTotal)
  end

  -- Zellen einer Zeile auf neue Spaltenbreiten setzen
  local function placeCells(row, widths)
    local x = 0
    for i, cell in ipairs(row.cells) do
      cell:ClearAllPoints()
      cell:SetPoint("LEFT", x, 0)
      cell:SetWidth(math.max(1, widths[i] - CELL_GAP))
      cell:SetShown(widths[i] > 0)  -- Breite 0 = Spalte abgewählt
      x = x + widths[i]
    end
    row:SetWidth(x)
  end

  -- Auf maxTotal verbreitern (anteilig), wenn die Tabelle schmaler ist; den Rest bekommt die erste Spalte
  local function stretchWidths(widths, maxTotal)
    local sum = 0
    for _, w in ipairs(widths) do sum = sum + w end
    if sum <= 0 or sum >= maxTotal then return widths end
    local used = 0
    for i, w in ipairs(widths) do
      widths[i] = math.floor(w * maxTotal / sum)
      used = used + widths[i]
    end
    widths[1] = widths[1] + (maxTotal - used)
    return widths
  end

  local function fillRow(row, cells, color)
    for i, cell in ipairs(row.cells) do
      cell:SetText(cells[i] or "")
      cell:SetTextColor(unpack(color))
    end
    row:Show()
  end

  local function recordCells(columns, record)
    local cells = {}
    for i, column in ipairs(columns) do
      cells[i] = column.value(record)
    end
    return cells
  end

  local function defaultRowColor(record)
    return record.isCurrent and Widgets.COLORS.highlight or WHITE
  end

  local plainText = Format.PlainText
  local TableOrder = ns.TableOrder

  ---------------------------------------------------------------------------
  -- Tabellen-Ansicht: Suchfeld, sortierbare Kopfzeile, Zeilen (Lazy Load), Summenzeile
  ---------------------------------------------------------------------------

  -- definition = { tab, group (optional), columns, records(characterKey), footer(columns, records, count),
  --   rowColor(record) optional (Standard: laufender Eintrag hervorgehoben, sonst weiß),
  --   onRowClick(record, mouseButton) optional,
  --   rowLink(record) optional: Spiel-Link der Zeile ("item:...", "quest:..."); Maus darüber zeigt den Spiel-Tooltip,
  --   rowTooltip(record) optional: { Titel, Zeile, ... } als eigener Tooltip der Zeile (wenn rowLink nichts liefert),
  --   hint = Locale-Key oder function(characterKey) -> Text optional (bricht in der Tabellenbreite um, die Zeilen rücken
  --   nach oben),
  --   empty = Locale-Key oder function(characterKey) -> Text optional: Hinweis ohne Einträge (Standard TABLE_EMPTY),
  --   help = Locale-Key oder function(characterKey) -> Text optional: Erklärung der Ansicht im "?"-Tooltip der Werkzeugzeile
  --   (statt eines dauerhaften Hinweises; hint bleibt für kurze Legenden wie "* = teilweise"),
  --   defaultColumns, presets optional (siehe oben),
  --   buttons = { { label = Locale-Key, onClick(), tip = Locale-Key optional (Standard <label>_TIP) }, ... } optional
  --   (neben dem Export-Button),
  --   revision() optional: Stand der Daten (z.B. Journal.Revision); dann wird nur bei geändertem Stand neu gefiltert
  --   und sortiert, höchstens alle REFRESH_SECONDS (große Journale), statt zusätzlich alle REFRESH_SECONDS,
  --   appendOnly optional: records() liefert älteste zuerst dieselbe Liste, die nur hinten wächst (oder eine neue);
  --   angezeigt neueste zuerst, ohne Kopie und mit Zwischenspeicher je Eintrag (TableOrder.NewAppendOnly). footer
  --   bekommt dann records = nil, nur count. Einträge ändern sich nicht, außer edits() optional meldet es,
  --   locale, language(), export optional: Texte, gewählte Sprache (Teil der Zwischenspeicher-Schlüssel) und das
  --   Export-Fenster (ToCsv, Show); ohne Angabe die von Level Time }
  -- Ergebnis: Ansicht { tab, group, Create(parent, width, height, layout) -> frame } für HistoryWindow.AddView; layout
  -- (optional) = { rowHeight, fill = true }
  local function addonLanguage()
    return ns.db and ns.db.language or ""
  end

  -- Text zu key, nil, wenn es ihn nicht gibt (L liefert für unbekannte Keys den Key selbst)
  local function optionalText(L, key)
    local text = L[key]
    if text ~= key then return text end
    return nil
  end

  -- Tooltip-Text eines Spaltenkopfs (siehe oben); L optional (Standard ns.L), auch für Tests
  local function headerTip(L, column)
    if column.tip then return L[column.tip] end
    return optionalText(L, column.header .. "_TIP") or L.TABLE_SORT_HINT
  end

  function TableView.HeaderTip(column, L)
    return headerTip(L or ns.L, column)
  end

  -- Tooltip eines Buttons der Werkzeugzeile: Beschriftung als Titel, Erklärung aus tip oder <label>_TIP
  -- (ohne Text keiner)
  local function attachButtonTip(L, widget, label, tip)
    Widgets.AttachTooltip(widget, function() return L[label] end,
      function() return optionalText(L, tip or label .. "_TIP") end)
  end

  function TableView.Create(definition)
    local L = definition.locale or ns.L
    local language = definition.language or addonLanguage
    local export = definition.export or ns.Export
    local columns = definition.columns
    local rowColor = definition.rowColor or defaultRowColor

    local function create(parent, width, height, layout)
      local rowHeight = layout and layout.rowHeight or DEFAULT_ROW_HEIGHT
      local fill = layout and layout.fill
      -- layout.noExport: Export und Spaltenwahl liegen nicht unten rechts; die Spaltenwahl steht in der Werkzeugzeile, den
      -- Export bietet das Fenster an (frame:ExportView), die untere Leiste entfällt
      local noExport = layout and layout.noExport
      local bottomBar = noExport and 0 or BOTTOM_BAR_HEIGHT
      local frame = CreateFrame("Frame", nil, parent)
      frame:SetAllPoints(parent)
      frame.offset = 0  -- Index vor dem ersten sichtbaren Eintrag

      -- Sichtbare Zeilen ohne Kopf- und Summenzeile bei toolbarRows Werkzeugzeilen. Zeilen-Widgets gibt es für eine
      -- Werkzeugzeile (der Normalfall); bei zwei bleiben die letzten verborgen
      local function rowsFor(toolbarCount, hintLines)
        return math.floor((height - toolbarCount * TOOLBAR_HEIGHT - hintLines * HINT_LINE_HEIGHT - bottomBar)
          / rowHeight) - 2
      end
      local rowCapacity = rowsFor(1, 0)
      local hintLines = 0
      local visibleRows = rowCapacity
      local allRecords, records = {}, {}  -- alle Einträge bzw. gefiltert und sortiert (ohne appendOnly)
      local view = definition.appendOnly and TableOrder.NewAppendOnly(columns)  -- angezeigte Einträge mit appendOnly
      local function visibleCount()
        if view then return view:Count() end
        return #records
      end
      local function visibleAt(position)
        if view then return view:At(position) end
        return records[position]
      end
      local filterText, filterInput = "", ""  -- Suchbegriff klein und ohne Farbcodes bzw. wie eingegeben
      local sort  -- { column, index, descending } oder nil (ursprüngliche Reihenfolge)

      -- Suchfeld oben rechts (Breite und Zeile setzt layoutToolbar)
      local filterBox = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
      filterBox:SetSize(FILTER_WIDTH, FILTER_HEIGHT)
      filterBox:SetPoint("TOPRIGHT", -SCROLLBAR_GAP, -2)
      filterBox:SetAutoFocus(false)
      local filterLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
      filterLabel:SetPoint("RIGHT", filterBox, "LEFT", -FILTER_LABEL_GAP, 0)

      -- "?" links von "Filter": Erklärung der Ansicht (definition.help) als Tooltip statt eines dauerhaften Hinweises
      local helpIcon
      if definition.help then
        helpIcon = Widgets.CreateHelpIcon(frame, function() return L[definition.tab] end, function()
          local help = definition.help
          if type(help) == "function" then return help(frame.characterKey) end
          return L[help]
        end)
        helpIcon:SetPoint("RIGHT", filterLabel, "LEFT", -TOOLBAR_GAP, 0)
      end

      local headerRow = createRow(frame, columns, "GameFontNormalSmall", rowHeight)
      headerRow:SetPoint("TOPLEFT", 0, -TOOLBAR_HEIGHT)
      local footerRow = createRow(frame, columns, "GameFontNormalSmall", rowHeight)

      local rows = {}
      local apply, isShown, markPresets  -- unten definiert
      for i = 1, rowCapacity do
        rows[i] = createRow(frame, columns, "GameFontHighlightSmall", rowHeight)
        rows[i]:SetPoint("TOPLEFT", 0, -TOOLBAR_HEIGHT - i * rowHeight)
      end

      -- Hover: Zeile unter der Maus hinterlegen (HookScript, damit Tooltip und Klick der Ansicht bleiben)
      local hoverR, hoverG, hoverB = Theme.RGB("buttonFaceHover")
      for _, row in ipairs(rows) do
        row.hover = row:CreateTexture(nil, "BACKGROUND")
        row.hover:SetAllPoints()
        row.hover:SetColorTexture(hoverR, hoverG, hoverB, 0.6)
        row.hover:Hide()
        row:EnableMouse(true)
        row:HookScript("OnEnter", function() row.hover:Show() end)
        row:HookScript("OnLeave", function() row.hover:Hide() end)
      end

      -- Klick auf eine Zeile (nur, wenn die Ansicht etwas damit macht); danach neu zeichnen
      if definition.onRowClick then
        for i, row in ipairs(rows) do
          row:EnableMouse(true)
          row:SetScript("OnMouseUp", function(_, mouseButton)
            local record = visibleAt(frame.offset + i)
            if not record then return end
            definition.onRowClick(record, mouseButton)
            frame:Render(frame.characterKey, false, true)
          end)
        end
      end

      -- Spiel-Tooltip des Links einer Zeile (Gegenstand, Quest). pcall: ein Client, der die Link-Art nicht kennt, zeigt
      -- dann einfach nichts statt eines Fehlers
      -- Ohne Link: eigener Tooltip aus rowTooltip (erste Zeile als Titel, weitere weiß und umbrochen)
      local function showRowTooltip(owner, record)
        local link = definition.rowLink and definition.rowLink(record)
        if link then
          GameTooltip:SetOwner(owner, "ANCHOR_CURSOR")
          if pcall(GameTooltip.SetHyperlink, GameTooltip, link) then GameTooltip:Show() else GameTooltip:Hide() end
          return
        end
        local lines = definition.rowTooltip and definition.rowTooltip(record)
        if not lines or not lines[1] then return end
        GameTooltip:SetOwner(owner, "ANCHOR_CURSOR")
        GameTooltip:SetText(lines[1], unpack(Widgets.COLORS.highlight))
        for i = 2, #lines do GameTooltip:AddLine(lines[i], 1, 1, 1, true) end
        GameTooltip:Show()
      end

      if definition.rowLink or definition.rowTooltip then
        for i, row in ipairs(rows) do
          row:EnableMouse(true)
          row:HookScript("OnEnter", function(self)
            local record = visibleAt(frame.offset + i)
            if record then showRowTooltip(self, record) end
          end)
          row:HookScript("OnLeave", function() GameTooltip:Hide() end)
        end
      end

      -- Leerer Zustand: statt nur Kopf und "Gesamt: 0" ein Hinweis in der Mitte
      local emptyText = frame:CreateFontString(nil, "OVERLAY", "GameFontDisable")
      emptyText:SetPoint("CENTER", frame, "CENTER", 0, 0)
      emptyText:Hide()

      -- Hinweis unter der Summenzeile, z.B. was ein Klick bewirkt; bricht in der Breite der Ansicht um
      local hint = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      hint:SetTextColor(unpack(Widgets.COLORS.muted))
      hint:SetPoint("BOTTOMLEFT", 0, bottomBar)
      hint:SetPoint("BOTTOMRIGHT", -SCROLLBAR_GAP, bottomBar)
      hint:SetJustifyH(LEFT)
      hint:SetWordWrap(true)
      hint:SetMaxLines(MAX_HINT_LINES)
      local hintWidth = width - SCROLLBAR_GAP

      -- Weitere Buttons der Ansicht rechts neben dem Export-Button (Position setzt layoutToolbar)
      local extraButtons = {}
      for i, button in ipairs(definition.buttons or {}) do
        local widget = Widgets.CreateButton(frame, EXTRA_BUTTON_WIDTH, FILTER_HEIGHT + 2, button.onClick)
        extraButtons[i] = { widget = widget, label = button.label }
        attachButtonTip(L, widget, button.label, button.tip)
      end

      local function draw()
        for i, row in ipairs(rows) do
          local record = i <= visibleRows and visibleAt(frame.offset + i)
          if record then
            fillRow(row, recordCells(columns, record), rowColor(record))
          else
            row:Hide()
          end
        end
      end

      local scrollBar
      local lastSignature, lastLive, lastCharacterKey, lastApplyAt = nil, nil, nil, 0  -- siehe Render
      local function scrollTo(offset)
        frame.offset = Widgets.ClampOffset(offset, visibleCount(), visibleRows)
        scrollBar:SetOffsetSilently(frame.offset)
        draw()
      end

      scrollBar = Widgets.CreateScrollBar(frame, scrollTo)

      -- Kopf, Zeilen und Bildlaufleiste unter toolbarRows Werkzeugzeilen (1 oder 2, layoutToolbar); die Leiste rechts
      -- der an die Kopftexte angepassten Spalten (fitColumns); die Summenzeile über den hintLines Zeilen des Hinweises
      local toolbarRows, tableRight = 1, tableWidth(columns)
      local function placeTable()
        local top = toolbarRows * TOOLBAR_HEIGHT
        visibleRows = math.min(rowCapacity, rowsFor(toolbarRows, hintLines))
        footerRow:ClearAllPoints()
        footerRow:SetPoint("BOTTOMLEFT", 0, bottomBar + hintLines * HINT_LINE_HEIGHT)
        headerRow:ClearAllPoints()
        headerRow:SetPoint("TOPLEFT", 0, -top)
        for i, row in ipairs(rows) do
          row:ClearAllPoints()
          row:SetPoint("TOPLEFT", 0, -top - i * rowHeight)
        end
        scrollBar:ClearAllPoints()
        scrollBar:SetPoint("TOPLEFT", tableRight + SCROLLBAR_GAP, -top - rowHeight)
        scrollBar:SetHeight(visibleRows * rowHeight)
      end
      placeTable()

      frame:EnableMouseWheel(true)
      frame:SetScript("OnMouseWheel", function(_, delta)
        scrollTo(frame.offset - delta * WHEEL_STEP)
      end)

      -- Standard-Spalten: defaultColumns, sonst die erste Vorlage, sonst die ersten DEFAULT_VISIBLE_COLUMNS
      local defaultColumns
      local defaultList = definition.defaultColumns or (definition.presets and definition.presets[1].columns)
      if defaultList then
        defaultColumns = {}
        for _, header in ipairs(defaultList) do defaultColumns[header] = true end
      end
      local function savedColumns()
        return ns.db and ns.db.tableColumns and ns.db.tableColumns[definition.tab]
      end
      function isShown(i)
        if i == 1 then return true end
        local saved = savedColumns()
        local flag = saved and saved[columns[i].header]
        if flag ~= nil then return flag end
        if defaultColumns then return defaultColumns[columns[i].header] == true end
        return i <= DEFAULT_VISIBLE_COLUMNS
      end
      function frame:IsColumnShown(i) return isShown(i) end

      local headerButtons = {}  -- unten angelegt: Klick sortiert
      local fittedLanguage      -- Sprache, für die die Spaltenbreiten gelten
      ns.RegisterApply(function() fittedLanguage = nil end)  -- Profilwechsel tauscht tableColumns

      -- Spalten an die Kopftexte anpassen, wenn sich die Sprache geändert hat (nicht je Aktualisierung)
      local function fitColumns()
        local current = language()
        if fittedLanguage == current then return end
        fittedLanguage = current
        for i, column in ipairs(columns) do headerRow.cells[i]:SetText(L[column.header]) end
        -- nur die sichtbaren Spalten teilen sich die Breite, abgewählte bekommen 0
        local shownColumns, shownCells, shownIndex = {}, {}, {}
        for i, column in ipairs(columns) do
          if isShown(i) then
            shownColumns[#shownColumns + 1], shownCells[#shownCells + 1], shownIndex[#shownIndex + 1] =
              column, headerRow.cells[i], i
          end
        end
        local maxTotal = width - SCROLLBAR_GAP - scrollBar:GetWidth()
        local fitted = fittedWidths(shownColumns, shownCells, maxTotal)
        if fill then stretchWidths(fitted, maxTotal) end
        -- festgelegte Breiten über dem Platz: alle anteilig kürzen (Zellen schneiden ab), sonst ragt die Tabelle aus dem Fenster
        local fittedSum = 0
        for _, w in ipairs(fitted) do fittedSum = fittedSum + w end
        if fittedSum > maxTotal then
          for position, w in ipairs(fitted) do fitted[position] = math.floor(w * maxTotal / fittedSum) end
        end
        local widths = {}
        for i in ipairs(columns) do widths[i] = 0 end
        for position, i in ipairs(shownIndex) do widths[i] = fitted[position] end
        for _, row in ipairs(rows) do placeCells(row, widths) end
        placeCells(headerRow, widths)
        placeCells(footerRow, widths)
        tableRight = headerRow:GetWidth()
        placeTable()
        local x = 0
        for i, button in ipairs(headerButtons) do
          button:ClearAllPoints()
          button:SetPoint("TOPLEFT", x, 0)
          button:SetSize(math.max(1, widths[i]), rowHeight)
          button:SetShown(widths[i] > 0)
          x = x + widths[i]
        end
      end

      local function showHeaders()
        fitColumns()
        for i, column in ipairs(columns) do
          local marker = ""
          if sort and sort.index == i then
            marker = sort.descending and SORT_DESCENDING or SORT_ASCENDING
          end
          headerRow.cells[i]:SetText(marker .. L[column.header])
          headerRow.cells[i]:SetTextColor(unpack(sort and sort.index == i and WHITE or Widgets.COLORS.highlight))
        end
      end

      local function showFooter()
        fillRow(footerRow, definition.footer(columns, not view and records or nil, visibleCount()),
          Widgets.COLORS.highlight)
      end

      -- Stand, bei dessen Änderung appendOnly-Zwischenspeicher verfallen: Sprache (Texte) und nachgetragene Werte
      local function cacheEpoch()
        local edits = definition.edits and definition.edits() or ""
        return language() .. ":" .. edits
      end

      -- Ohne Einträge der Hinweis der Ansicht (empty), mit Einträgen, aber ohne Treffer für den Filter TABLE_NO_MATCH
      local function showEmpty()
        local text
        if #allRecords == 0 then
          local empty = definition.empty
          if type(empty) == "function" then text = empty(frame.characterKey) elseif empty then text = L[empty] end
          text = text or L.TABLE_EMPTY
        elseif visibleCount() == 0 and filterText ~= "" then
          text = string.format(L.TABLE_NO_MATCH, filterInput)
        end
        if text then emptyText:SetText(text) end
        emptyText:SetShown(text ~= nil)
      end

      -- Filter und Sortierung auf alle Einträge anwenden und neu zeichnen
      function apply()
        if view then
          view:Update(allRecords, filterText, sort, cacheEpoch())
        else
          records = TableOrder.FilterAndSort(columns, allRecords, filterText, sort)
        end
        showHeaders()
        scrollBar:SetRange(math.max(0, visibleCount() - visibleRows))
        scrollTo(frame.offset)
        showFooter()
        showEmpty()
        if markPresets then markPresets() end
      end

      -- Nach einer Spalte sortieren: erst absteigend, beim nächsten Aufruf für dieselbe Spalte aufsteigend
      function frame:SortBy(index)
        if sort and sort.index == index then
          sort.descending = not sort.descending
        else
          -- Zahlen zuerst absteigend (größte oben), Text-Spalten aufsteigend (A-Z)
          sort = { column = columns[index], index = index, descending = columns[index].align ~= "LEFT" }
        end
        frame.offset = 0
        apply()
      end

      -- Klick auf einen Spaltenkopf sortiert
      local x = 0
      for i, column in ipairs(columns) do
        local headerButton = CreateFrame("Button", nil, headerRow)
        headerButton:SetPoint("TOPLEFT", x, 0)
        headerButton:SetSize(column.width, rowHeight)
        headerButton:SetScript("OnClick", function() frame:SortBy(i) end)
        -- Voller Kopftext (falls er trotz allem abgeschnitten ist), darunter was die Spalte zeigt oder wie man sortiert
        Widgets.AttachTooltip(headerButton, function() return L[column.header] end, function()
          local tip = headerTip(L, column)
          if tip == L.TABLE_SORT_HINT then return tip end
          return tip .. "\n" .. L.TABLE_SORT_HINT
        end)
        headerButtons[i] = headerButton
        x = x + column.width
      end

      -- Zeilen auf Einträge beschränken, deren Text den Suchbegriff enthält (ohne Groß-/Kleinschreibung)
      function frame:SetFilter(text)
        filterInput = plainText(text)
        filterText = filterInput:lower()
        frame.offset = 0
        apply()
      end

      filterBox:SetScript("OnTextChanged", function(self) frame:SetFilter(self:GetText()) end)
      filterBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)

      -- Aktuell angezeigte (gefilterte und sortierte) Einträge, z.B. für den Export
      function frame:GetVisibleRecords()
        if view then return view:List() end
        return records
      end

      -- Angezeigte Zeilen als CSV (Spaltenköpfe in der aktuellen Sprache, Zellen ohne Farbcodes)
      function frame:BuildCsv()
        local headers, rowsText = {}, {}
        for i, column in ipairs(columns) do
          headers[i] = L[column.header]
        end
        for position = 1, visibleCount() do
          local cells = recordCells(columns, visibleAt(position))
          for i, cell in ipairs(cells) do
            cells[i] = plainText(cell)
          end
          table.insert(rowsText, cells)
        end
        return export.ToCsv(headers, rowsText, L.CSV_SEPARATOR)
      end

      -- Angezeigte Zeilen im Export-Fenster (Knopf unten rechts oder im Fensterkopf)
      function frame:ExportView()
        export.Show(L[definition.tab], frame:BuildCsv())
      end

      -- Kennzahlen aus der Summenzeile (dieselben Werte wie unten in der Tabelle): { { value, label }, ... }, höchstens
      -- MAX_KPIS; die erste ist die Hauptzahl. Bei mehreren Werten steht die erste Spalte ("Gesamt") nur als Beschriftung der
      -- Zeile, ein einzelner Wert (Anzahl) trägt den Namen der Ansicht.
      function frame:Kpis()
        local cells = definition.footer(columns, not view and records or nil, visibleCount())
        local filled = {}
        for i = 1, #columns do
          local text = cells[i] and plainText(tostring(cells[i])) or ""
          if text ~= "" and isShown(i) then filled[#filled + 1] = { index = i, text = text } end
        end
        if #filled == 0 then return {} end
        if #filled == 1 then return { { value = filled[1].text, label = L[definition.tab] } } end
        local list = {}
        for _, cell in ipairs(filled) do
          if cell.index > 1 and #list < MAX_KPIS then
            list[#list + 1] = { value = cell.text, label = L[columns[cell.index].header] }
          end
        end
        return list
      end

      local exportButton = Widgets.CreateButton(frame, EXPORT_BUTTON_WIDTH, FILTER_HEIGHT + 2, function()
        frame:ExportView()
      end)
      exportButton:SetShown(not noExport)
      exportButton:SetPoint("BOTTOMRIGHT", -SCROLLBAR_GAP, 2)
      attachButtonTip(L, exportButton, "EXPORT")

      -- Spaltenwahl (nur bei mehr als DEFAULT_VISIBLE_COLUMNS Spalten): Liste mit Häkchen, bleibt nach jedem Klick offen
      local columnsButton
      local function openColumnChooser()
        local entries = {}
        for i = 2, #columns do
          entries[#entries + 1] = { key = i, text = (isShown(i) and "[x] " or "[   ] ") .. L[columns[i].header] }
        end
        ns.Dropdown.Open(columnsButton, { entries = entries, onPick = function(i)
          ns.db.tableColumns[definition.tab] = ns.db.tableColumns[definition.tab] or {}
          ns.db.tableColumns[definition.tab][columns[i].header] = not isShown(i)
          if sort and not isShown(sort.index) then sort = nil end
          fittedLanguage = nil
          apply()
          openColumnChooser()
        end })
      end
      if #columns > DEFAULT_VISIBLE_COLUMNS then
        columnsButton = Widgets.CreateButton(frame, COLUMNS_BUTTON_WIDTH, FILTER_HEIGHT + 2, openColumnChooser)
        attachButtonTip(L, columnsButton, "TABLE_COLUMNS")
      end

      -- Spalten-Vorlagen als Chips (links in der Werkzeugzeile): ein Klick setzt die sichtbaren Spalten, die Vorlage zur
      -- aktuellen Auswahl leuchtet
      local presetChips = {}
      local function presetMatches(preset)
        local wanted = {}
        for _, header in ipairs(preset.columns) do wanted[header] = true end
        for i = 2, #columns do
          if isShown(i) ~= (wanted[columns[i].header] == true) then return false end
        end
        return true
      end
      function markPresets()  -- vorn deklariert; apply ruft sie nach jedem Zeichnen
        for i, chip in ipairs(presetChips) do chip:SetOn(presetMatches(definition.presets[i])) end
      end
      local function applyPreset(preset)
        local wanted = {}
        for _, header in ipairs(preset.columns) do wanted[header] = true end
        local saved = {}
        for i = 2, #columns do saved[columns[i].header] = wanted[columns[i].header] == true end
        ns.db.tableColumns[definition.tab] = saved
        if sort and not isShown(sort.index) then sort = nil end
        fittedLanguage = nil
        apply()
      end
      for i, preset in ipairs(definition.presets or {}) do
        local chip = Widgets.CreateChip(frame, "", function() applyPreset(preset) end)
        chip:SetHeight(FILTER_HEIGHT + 2)
        presetChips[i] = chip
        attachButtonTip(L, chip, preset.label, preset.tip)
      end

      -- Werkzeugzeile in der gewählten Sprache: Vorlagen und Buttons so breit wie ihr Text nebeneinander, rechts "?",
      -- "Filter" und das Suchfeld. Passt das Feld nicht mehr in voller Breite daneben, wird es schmaler (bis
      -- FILTER_MIN_WIDTH), sonst bekommt es eine eigene zweite Zeile und die Tabelle rückt nach unten. Nur bei
      -- Sprachwechsel, nicht je Render.
      local toolbarLanguage
      local function layoutToolbar()
        local current = language()
        if toolbarLanguage == current then return end
        toolbarLanguage = current
        Widgets.SetButtonText(exportButton, L.EXPORT, EXPORT_BUTTON_WIDTH)
        local right = 0
        local function place(widget)
          widget:ClearAllPoints()
          widget:SetPoint("TOPLEFT", right + (right > 0 and TOOLBAR_GAP or 0), -1)
          right = right + (right > 0 and TOOLBAR_GAP or 0) + widget:GetWidth()
        end
        for i, chip in ipairs(presetChips) do
          chip:SetText(L[definition.presets[i].label])
          place(chip)
        end
        for _, button in ipairs(extraButtons) do
          Widgets.SetButtonText(button.widget, L[button.label], EXTRA_BUTTON_WIDTH)
          place(button.widget)
        end
        if columnsButton then
          Widgets.SetButtonText(columnsButton, L.TABLE_COLUMNS, COLUMNS_BUTTON_WIDTH)
          if noExport then
            place(columnsButton)
          else
            columnsButton:ClearAllPoints()
            columnsButton:SetPoint("BOTTOMRIGHT", exportButton, "BOTTOMLEFT", -TOOLBAR_GAP, 0)
          end
        end
        filterLabel:SetText(L.FILTER)
        local labelWidth = math.ceil(filterLabel:GetStringWidth() or 0)
        local room = width - SCROLLBAR_GAP - right - TOOLBAR_GAP - labelWidth - FILTER_LABEL_GAP
          - (helpIcon and HELP_ROOM or 0)
        toolbarRows = room >= FILTER_MIN_WIDTH and 1 or 2
        filterBox:ClearAllPoints()
        filterBox:SetPoint("TOPRIGHT", -SCROLLBAR_GAP, -2 - (toolbarRows - 1) * TOOLBAR_HEIGHT)
        filterBox:SetWidth(toolbarRows == 1 and math.min(FILTER_WIDTH, room) or FILTER_WIDTH)
        placeTable()
      end

      -- Zeilen der Werkzeugzeile (1 oder 2), für Tests
      function frame:ToolbarRows()
        return toolbarRows
      end

      -- Nur der laufende Eintrag (Level, Session, Instanz-Durchgang) hat sich geändert, z.B. seine Sekunden: ohne Filter
      -- und Sortierung steht er auch in der Anzeige vorne, dann reicht es, ihn dort zu ersetzen und neu zu zeichnen,
      -- statt jede Sekunde alle Einträge zu filtern und zu sortieren (Roadmap 213). Sonst wie bisher alles neu, außer
      -- solange die Drosselung großer Journale greift (fullAllowed false).
      local function updateLive(newest, live, fullAllowed)
        if not view and newest and newest.isCurrent and filterText == "" and not sort and records[1]
          and records[1].isCurrent then
          records[1] = newest
          draw()
          showFooter()
        elseif fullAllowed then
          lastApplyAt = GetTime()
          apply()
        else
          return
        end
        lastLive = live
      end

      -- Hinweis setzen und seine Zeilen zählen (Breite ohne Umbruch geteilt durch die Breite der Ansicht); ändert sich
      -- die Zahl, rücken Summenzeile und Zeilen. Rückgabe: true, wenn sich die Anordnung geändert hat
      local shownHint
      local function showHint()
        local text = definition.hint
        if type(text) == "function" then text = text(frame.characterKey) elseif text then text = L[text] end
        text = text or ""  -- "Klick auf den Kopf sortiert" steht im Tooltip der Spaltenköpfe
        if text == shownHint then return false end
        shownHint = text
        hint:SetText(text)
        -- GetUnboundedStringWidth: volle Breite auch bei Umbruch (alle Clients, auch Blizzards Classic-Era-UI nutzt sie);
        -- ohne sie (Test-Stub) GetStringWidth
        local full = hint.GetUnboundedStringWidth and hint:GetUnboundedStringWidth() or hint:GetStringWidth() or 0
        local lines = text == "" and 0 or math.max(1, math.min(MAX_HINT_LINES, math.ceil(full / hintWidth)))
        if lines == hintLines then return false end
        hintLines = lines
        placeTable()
        return true
      end

      -- Für Tests: Zeilen des Hinweises und der angezeigte Leer-/Kein-Treffer-Text (nil, wenn verborgen)
      function frame:HintLines()
        return hintLines, hint
      end

      function frame:EmptyText()
        return emptyText:IsShown() and emptyText:GetText() or nil
      end

      -- force erzwingt das Neuzeichnen (nach Klick auf eine Zeile, die z.B. Favoriten ändert)
      function frame:Render(characterKey, selectionChanged, force)
        frame.characterKey = characterKey
        layoutToolbar()
        local hintChanged = showHint()
        allRecords = definition.records(characterKey)
        if selectionChanged then frame.offset = 0 end
        -- Das Fenster ruft Render jede Sekunde; Filtern und Sortieren aller Einträge nur, wenn sich etwas geändert hat:
        -- Charakter, Sprache, Anzahl, der jüngste Eintrag, Journal-Stand bzw. spätestens alle 5 s. Ändert sich nur der
        -- laufende Eintrag (live), ersetzt updateLive ihn, wo das reicht.
        local newest = allRecords[definition.appendOnly and #allRecords or 1]
        local freshness = definition.revision and definition.revision() or math.floor(GetTime() / REFRESH_SECONDS)
        local signature = table.concat({ characterKey or "", language(), #allRecords,
          newest and (newest.time or newest.startedAt or 0) or 0, freshness }, ":")
        local live = table.concat({ newest and newest.seconds or 0, newest and newest.xp or 0 }, ":")
        local urgent = selectionChanged or force or hintChanged or characterKey ~= lastCharacterKey
        -- Große Journale: neue Einträge höchstens alle REFRESH_SECONDS einsortieren (Charakterwechsel sofort)
        local throttled = definition.revision and GetTime() - lastApplyAt < REFRESH_SECONDS
        if not urgent and (signature == lastSignature or throttled) then
          if live ~= lastLive then updateLive(newest, live, signature == lastSignature and not throttled) end
          return
        end
        lastSignature, lastLive, lastApplyAt, lastCharacterKey = signature, live, GetTime(), characterKey
        apply()
      end

      return frame
    end

    return { tab = definition.tab, group = definition.group, hint = definition.hint, help = definition.help,
      allCharacters = definition.allCharacters, after = definition.after, Create = create }
  end
end)
