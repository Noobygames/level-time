-- Schlachtfeld-Rangliste (LT-593, Einstellung bgOverview, Standard an; Taste in Assist/BattlegroundKey.lua):
-- mittiges Theme-Fenster (Frame LevelTimerBattlegroundOverview), nur solange die Taste gehalten wird und nur im
-- Schlachtfeld. Links die Rangliste aus C_PvP.GetScoreInfo (nicht in Classic Era, dort gibt es die Rangliste nicht).
-- Geheime Werte (Forever, laufende Partie: killingBlows, deaths, damageDone, healingDone, honorGained):
--   * nie verglichen, sortiert, addiert oder auf nil geprüft; Anzeige nur über fontString:SetText(AbbreviateNumbers(x)),
--     also ohne Widgets.SetTextIfChanged (das vergleicht den Wert)
--   * Sortierung nur nativ über SortBattlefieldScoreData(Art); erneuter Aufruf kehrt die Richtung um
--   * nutzbar sind nur die immer lesbaren Felder: name, faction (0 Horde, 1 Allianz), classToken; guid ist geheim
-- Klassenverteilung (LT-601): je Team eine Zeile unter dem Kopf, Klassensymbol mit Anzahl; immer beide Teams, ohne Filter.
-- Keine Heiler-Schätzung: die Spezialisierung ist nicht lesbar, nach Klasse geschätzt lag sie im Spiel daneben.
-- Spaltenköpfe: Breite nach dem gemessenen Text (mindestens COLUMN_WIDTH), Sortierpfeil als Textur, Richtung selbst gemerkt.
-- Links die Platznummer in der Reihenfolge des Spiels; die eigene Zeile steht immer oben (auch bei fremdem Filter).
-- Zeilen: neutrale Zebrastreifen, Fraktion als schmale Farbmarke links (Horde rot, Allianz blau); die eigene Zeile hat
-- weißen Namen, goldene breitere Marke, schwachen Goldgrund und eine Trennlinie darunter.
-- Rechts die Spalte "Ziele": laufende Eroberungen als Balken (UI/CaptureBar.lua, kürzeste Zeit zuerst) und im Alteractal
-- darüber die Stände der Türme und Friedhöfe je Fraktion (Status.Standing()).
-- Ganz rechts die Karte des Schlachtfelds mit Zielen und Flaggen (UI/BattlegroundMap.lua).
-- Ehre ("cp") kennt nur Forevers Kamelot-Oberfläche. Den Mannschaftsstand (im Alteractal die Verstärkung, LT-595) liefern
-- die Widgets oben mittig (Status.ShownScores): er steht hinter dem Spielstand im Kopf (Einstellung bgDisplayScore).
local _, ns = ...
if ns.INERT then return end  -- veraltete Basis oder Level Time: Platzhalter-Namespace, keine Rahmen anlegen
local L = ns.L
local Theme = ns.Theme
local Status = ns.BattlegroundStatus
local SCORE_SEPARATOR = "  |  "  -- zwischen Spielstand und Teamstand im Kopf

ns.RegisterDefaults({
  settings = {
    bgOverview = true,
    bgOverviewTab = true,
  },
})

local Overview = {}
ns.BattlegroundOverview = Overview

local REFRESH_SECONDS = 3
local VISIBLE_ROWS = 14  -- bis zu 80 Spieler (Alteractal): feste Zeilenzahl plus Mausrad
local ROW_HEIGHT = 18  -- dokumentierte Dichte-Ausnahme (DESIGN.md): Ranglisten-Zeilen sind dichter als ROW_COMPACT
local PADDING = 12
local CELL_GAP = 8  -- Abstand rechtsbündiger Zahlen zum Spaltenrand
local NAME_WIDTH = 190
local COLUMN_WIDTH = 74  -- Mindestbreite einer Spalte; längere Kopfzeilen (fr/es) machen sie breiter
local SORT_ARROW_TEXTURE = "Interface\\Buttons\\UI-SortArrow"  -- Blizzards Sortierpfeil (in Forever, Era und Retail vorhanden)
local SORT_ARROW_WIDTH, SORT_ARROW_HEIGHT = 9, 8
local SORT_ARROW_GAP = 4  -- Abstand zwischen Pfeil und Spaltentitel
-- Texturausschnitt: Annahme absteigend = Grundstellung, aufsteigend = senkrecht gespiegelt (Blizzards Auktionshaus spiegelt
-- bei "reversed" so); Richtung und erster Klick = absteigend sind im Spiel zu prüfen (Checkliste BT-sortarrow)
local ARROW_COORDS_DESCENDING = { 0, 0.5625, 0, 1 }
local ARROW_COORDS_ASCENDING = { 0, 0.5625, 1, 0 }
local MARK_WIDTH = 3
local OWN_MARK_WIDTH = 5
local DIVIDER_HEIGHT = 1
local ZEBRA_ALPHA = 0.05
local CHIP_UNDERLINE_HEIGHT = 2  -- aktiver Filter: Marke unten wie bei den Reitern (Widgets.CreateTab)
local CLASS_GAP = ns.Widgets.GROUP_GAP  -- Abstand zwischen Beschriftung und Klassenfeldern der Klassenzeilen
local MIN_RANK_WIDTH = 26  -- Platznummer links; breiter, wenn "88." in der Schrift mehr braucht (AV: 80 Spieler)
local RANK_SAMPLE = "88."
local RANK_GAP = ns.Widgets.LINE_GAP
local rankWidth = MIN_RANK_WIDTH
local PANEL_ALPHA = 0.98  -- fast deckend: Namensplaketten dahinter dürfen nicht durchscheinen
local DEFAULT_OFFSET_Y = 80  -- über der Spielerleiste
local HEADER_HEIGHT = 20
local CHIP_PADDING = 16  -- Rand links und rechts um den Chip-Text
local OBJECTIVES_WIDTH = 240  -- Spalte "Ziele" rechts (Balken füllen sie)
local MAP_WIDTH = 240  -- Spalte "Karte" ganz rechts (UI/BattlegroundMap.lua, LT-593/LT-630)
local OBJECTIVES_UPDATE_SECONDS = 1
local STANDING_LINES = 2  -- Türme, Friedhöfe
local FACTION_HORDE, FACTION_ALLIANCE = 0, 1
-- Fraktionsfarbe (DESIGN.md: Horde #ff5050, Allianz #5fa8ff)
local FACTION_TINT = { [FACTION_HORDE] = "bad", [FACTION_ALLIANCE] = "info" }
local SUMMARY_LINES = 2  -- Horde, Allianz
local ICON_SIZE = 14
local CLASS_ICONS = "Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes"
local ICON_ATLAS_SIZE = 256
local CLASS_ORDER = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID",
  "DEATHKNIGHT", "MONK", "DEMONHUNTER", "EVOKER" }
local OWN_ALPHA = 0.12
local NO_CLASSES = "–"  -- Team ohne Spieler
local ALL = "all"  -- Filter ohne Fraktion (bewusst nicht nil)
-- Spalten: Titel-Schlüssel, Feld der Rangliste, Sortierart von SortBattlefieldScoreData
local COLUMNS = {
  { label = "BG_COL_KB", field = "killingBlows", sort = "kills" },
  { label = "BG_COL_DEATHS", field = "deaths", sort = "deaths" },
  { label = "BG_COL_DAMAGE", field = "damageDone", sort = "damage" },
  { label = "BG_COL_HEALING", field = "healingDone", sort = "healing" },
}
local HONOR_COLUMN = { label = "BG_COL_HONOR", field = "honorGained", sort = "cp" }

-- Übersicht gibt es, wo das Spiel die Rangliste liefert (nicht Classic Era)
function Overview.IsAvailable()
  return ns.Client.HasBattlegroundScores()
end

local function columns()
  local list = { unpack(COLUMNS) }
  if ns.Client.IsForever() then table.insert(list, HONOR_COLUMN) end
  return list
end

local function isEnabled()
  return Overview.IsAvailable() and ns.db ~= nil and ns.db.bgOverview == true
end

local frame = CreateFrame("Frame", ns.GlobalName("BattlegroundOverview"), UIParent, "BackdropTemplate")
frame:SetPoint("CENTER", UIParent, "CENTER", 0, DEFAULT_OFFSET_Y)
frame:SetFrameStrata("DIALOG")
frame:EnableMouseWheel(true)
frame:Hide()
Theme.RegisterPanel(frame, PANEL_ALPHA)

local title = frame:CreateFontString(nil, "OVERLAY", Theme.Font("heading"))
title:SetPoint("TOPLEFT", frame, "TOPLEFT", PADDING, -PADDING)
local runtime = frame:CreateFontString(nil, "OVERLAY", Theme.Font("body"))
runtime:SetPoint("LEFT", title, "RIGHT", PADDING, 0)
runtime:SetTextColor(Theme.RGB("muted"))
local note = frame:CreateFontString(nil, "OVERLAY", Theme.Font("body"))
note:SetTextColor(Theme.RGB("muted"))

local filter = ALL  -- ALL oder FACTION_HORDE/FACTION_ALLIANCE
local offset = 0    -- Zeilen, die oben weggescrollt sind
local entries = {}  -- gefilterte Einträge in der Reihenfolge des Spiels, ohne die eigene Zeile
local ownEntry      -- eigene Zeile: steht immer oben, scrollt nicht mit (nil = nicht in der Auswahl)
local rows = {}
local summaries = {}  -- je Fraktion ein Rahmen mit Beschriftung und festen Klassenfeldern (slots)
local ownDivider = frame:CreateTexture(nil, "ARTWORK")
ownDivider:SetColorTexture(Theme.RGB("divider"))
ownDivider:Hide()
local classCounts = { [FACTION_HORDE] = {}, [FACTION_ALLIANCE] = {} }  -- Klasse -> Anzahl, alle Spieler
local chips = {}
local chipUnderlines = {}  -- Chip -> Marke unter dem aktiven Filter (wie Widgets.CreateTab)
local headers = {}
local sortKey  -- zuletzt gewählte Sortierart (Pfeil an der Spalte)
local sortDescending = true  -- Richtung merken wir selbst: das Spiel liefert sie nicht (erster Klick = absteigend)
local columnWidths = {}  -- Breite je Spalte (Mindestbreite oder Kopfbreite mit Pfeil)
local function columnOffset(index)  -- Abstand der Spalte vom Beginn der Zahlenspalten
  local x = 0
  for previous = 1, index - 1 do x = x + columnWidths[previous] end
  return x
end
local objectiveBars = {}
local overviewMap  -- Karte der Spalte "Karte" (BattlegroundMap.Create), erst beim ersten Aufbau
local objectivesHeader = frame:CreateFontString(nil, "OVERLAY", Theme.Font("body"))
objectivesHeader:SetTextColor(Theme.RGB("accent"))
local objectivesEmpty = frame:CreateFontString(nil, "OVERLAY", Theme.Font("body"))
objectivesEmpty:SetTextColor(Theme.RGB("muted"))
local standingLines = {}

-- Textknopf: Farbe aus button.color() (Zustand), unter der Maus Gold-Hover; Tooltip aus tipKey/titleText
local function paint(button, hovered)
  button.label:SetTextColor(Theme.RGB(hovered and "goldHover" or button.color()))
end

local function textButton(parent, onClick)
  local button = CreateFrame("Button", nil, parent)
  button.label = button:CreateFontString(nil, "OVERLAY", Theme.Font("body"))
  button.label:SetPoint("CENTER", button, "CENTER", 0, 0)
  button.color = function() return "accent" end
  button:SetScript("OnClick", onClick)
  button:HookScript("OnEnter", function(self) paint(self, true) end)
  button:HookScript("OnLeave", function(self) paint(self, false) end)
  ns.Widgets.AttachTooltip(button, function() return button.titleText end, function() return L[button.tipKey] end)
  return button
end

local function readCount()
  local count = GetNumBattlefieldScores()
  if ns.IsSecret(count) or type(count) ~= "number" then return 0 end
  return count
end

local function countClass(info)
  local counts = not ns.IsSecret(info.faction) and classCounts[info.faction]
  local class = info.classToken
  if counts and not ns.IsSecret(class) and type(class) == "string" then counts[class] = (counts[class] or 0) + 1 end
end

local function collect()
  entries, ownEntry = {}, nil
  classCounts = { [FACTION_HORDE] = {}, [FACTION_ALLIANCE] = {} }
  local own = Status.OwnIdentity()
  local rank = 0  -- Platz in der Reihenfolge des Spiels (nach Filter)
  for index = 1, readCount() do
    local info = C_PvP.GetScoreInfo(index)
    if type(info) == "table" then countClass(info) end
    local shown = type(info) == "table" and (filter == ALL or (not ns.IsSecret(info.faction) and info.faction == filter))
    if shown then rank = rank + 1 end
    if type(info) == "table" and not ownEntry and Status.IsOwn(info, own) then
      -- eigene Zeile immer oben, auch wenn der Filter die eigene Fraktion ausblendet (dann ohne Platz)
      ownEntry = { info = info, own = true, rank = shown and rank or nil }
    elseif shown then
      table.insert(entries, { info = info, own = false, rank = rank })
    end
  end
end

-- Zeilen unter der angehefteten eigenen Zeile
local function scrollRows()
  return ownEntry and VISIBLE_ROWS - 1 or VISIBLE_ROWS
end

local function clampOffset()
  offset = math.max(0, math.min(offset, #entries - scrollRows()))
end

-- Angezeigter Eintrag in Zeile index: zuerst die eigene Zeile, darunter die gescrollte Liste
local function entryAt(index)
  if ownEntry then
    if index == 1 then return ownEntry end
    index = index - 1
  end
  return entries[offset + index]
end

local function drawRow(row, entry, cols, rowIndex)
  if not entry then
    row:Hide()
    return
  end
  local info = entry.info
  local faction = not ns.IsSecret(info.faction) and info.faction
  local tint = entry.own and "gold" or FACTION_TINT[faction]
  row.mark:SetShown(tint ~= nil)
  row.mark:SetWidth(entry.own and OWN_MARK_WIDTH or MARK_WIDTH)
  if tint then row.mark:SetColorTexture(Theme.RGB(tint)) end
  if entry.own then
    row.background:SetColorTexture(Theme.RGB("gold"))
    row.background:SetAlpha(OWN_ALPHA)
  else
    row.background:SetColorTexture(1, 1, 1, 1)
    row.background:SetAlpha(ZEBRA_ALPHA)
  end
  row.background:SetShown(entry.own or rowIndex % 2 == 0)
  ns.Widgets.SetTextIfChanged(row.name, ns.IsSecret(info.name) and "?" or info.name)
  -- eigene Zeile: Klassenfarbe wäre auf Gold schlecht lesbar
  row.name:SetTextColor(unpack(entry.own and { Theme.RGB("text") } or Theme.ClassColor(info.classToken, { Theme.RGB("text") })))
  ns.Widgets.SetTextIfChanged(row.rank, entry.rank and (entry.rank .. ".") or "")
  for index, cell in ipairs(row.cells) do
    local column = cols[index]
    -- geheimer Wert: nur durchreichen, nie vergleichen (daher kein SetTextIfChanged)
    if column then cell:SetText(AbbreviateNumbers(info[column.field])) end
    cell:SetShown(column ~= nil)
  end
  row:Show()
end

-- Klassensymbol (oder klassenfarbiger Name, wo das Symbolblatt fehlt) samt Anzahl
local function classEntry(class, count)
  local coords = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
  if coords then
    return string.format("|T%s:%d:%d:0:0:%d:%d:%d:%d:%d:%d|t%d", CLASS_ICONS, ICON_SIZE, ICON_SIZE, ICON_ATLAS_SIZE,
      ICON_ATLAS_SIZE, coords[1] * ICON_ATLAS_SIZE, coords[2] * ICON_ATLAS_SIZE, coords[3] * ICON_ATLAS_SIZE,
      coords[4] * ICON_ATLAS_SIZE, count)
  end
  local name = LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class] or class
  local color = Theme.ClassColor(class)
  local hex = color and string.format("|cff%02x%02x%02x", color[1] * 255, color[2] * 255, color[3] * 255) or ""
  return string.format("%s%s|r %d", hex, name, count)
end

-- Verteilung eines Teams: { classes = { { class, count } } }
local function distribution(faction)
  local result = { classes = {} }
  for _, class in ipairs(CLASS_ORDER) do
    local count = classCounts[faction][class]
    if count then
      table.insert(result.classes, { class = class, count = count })
    end
  end
  return result
end

function Overview.Distribution(faction) return distribution(faction) end

-- Klassenzeilen: je Klasse (CLASS_ORDER) ein festes Feld, damit Horde und Allianz untereinander ausgerichtet sind;
-- Klassen, die in keinem Team vorkommen, haben kein Feld. Beschriftungsbreite = breitere der beiden Beschriftungen.
local function drawSummaries()
  local used = {}
  for _, class in ipairs(CLASS_ORDER) do
    if classCounts[FACTION_HORDE][class] or classCounts[FACTION_ALLIANCE][class] then table.insert(used, class) end
  end
  local labelWidth, slotWidth = 0, 0
  for faction, summary in pairs(summaries) do
    local name = faction == FACTION_HORDE and L.THEME_HORDE or L.THEME_ALLIANCE
    ns.Widgets.SetTextIfChanged(summary.label, Theme.Hex(FACTION_TINT[faction]) .. name .. "|r")
    labelWidth = math.max(labelWidth, summary.label:GetStringWidth() or 0)
    for _, class in ipairs(CLASS_ORDER) do
      local count = classCounts[faction][class]
      local slot = summary.slots[class]
      if count and not slot then
        slot = summary:CreateFontString(nil, "OVERLAY", Theme.Font("body"))
        slot:SetJustifyH("LEFT")
        summary.slots[class] = slot
      end
      if slot then
        slot:SetShown(count ~= nil)
        if count then
          ns.Widgets.SetTextIfChanged(slot, classEntry(class, count))
          slotWidth = math.max(slotWidth, slot:GetStringWidth() or 0)
        end
      end
    end
    summary.empty:SetShown(next(classCounts[faction]) == nil)
  end
  slotWidth = slotWidth + CLASS_GAP
  for _, summary in pairs(summaries) do
    summary.empty:ClearAllPoints()
    summary.empty:SetPoint("LEFT", summary, "LEFT", labelWidth + CLASS_GAP, 0)
    for position, class in ipairs(used) do
      local slot = summary.slots[class]
      if slot then
        slot:ClearAllPoints()
        slot:SetPoint("LEFT", summary, "LEFT", labelWidth + CLASS_GAP + (position - 1) * slotWidth, 0)
      end
    end
  end
end

-- Türme und Friedhöfe (nur Alteractal): zwei Zeilen über den Balken (Texte wie im Schlachtfeld-Fenster)
local function drawStanding()
  local lines = ns.BattlegroundDisplay.StandingLines()
  for index, line in ipairs(standingLines) do ns.Widgets.SetTextIfChanged(line, lines[index] or "") end
end

-- Laufende Eroberungen als Balken, kürzeste Zeit zuerst; ohne Eroberung ein Hinweis
local function drawObjectives()
  local list = Status.Objectives()
  for index = 1, VISIBLE_ROWS do
    local bar = objectiveBars[index]
    if list[index] then
      bar:SetEntry(list[index])
      bar:Show()
    else
      bar:Hide()
    end
  end
  objectivesEmpty:SetShown(#list == 0)
  drawStanding()
  if overviewMap then overviewMap:Refresh() end
end

local function redraw()
  collect()
  drawObjectives()
  drawSummaries()
  clampOffset()
  local cols = columns()
  for index = 1, VISIBLE_ROWS do drawRow(rows[index], entryAt(index), cols, index) end
  ownDivider:SetShown(ownEntry ~= nil)
  -- Spielstand wie im Schlachtfeld-Fenster: Vorbereitung mit Countdown, Läuft, Beendet
  local matchText, scoreLine = ns.BattlegroundDisplay.MatchLine(), ns.BattlegroundDisplay.ScoreLine()
  ns.Widgets.SetTextIfChanged(runtime, matchText and scoreLine and matchText .. SCORE_SEPARATOR .. scoreLine
    or matchText or scoreLine or "")
  local first, last = offset + 1, math.min(#entries, offset + scrollRows())
  ns.Widgets.SetTextIfChanged(note, #entries > 0 and string.format(L.BG_OVERVIEW_RANGE, first, last, #entries) or "")
end

local function setFilter(value)
  filter, offset = value, 0
  for _, chip in ipairs(chips) do
    paint(chip, false)
    chipUnderlines[chip]:SetShown(chip.value == filter)
  end
  redraw()
end

-- Pfeil an den Spaltenköpfen: nur an der zuletzt sortierten Spalte
local function updateSortArrows()
  for _, header in ipairs(headers) do
    local sorted = header.sort == sortKey
    header.arrow:SetShown(sorted)
    if sorted then header.arrow:SetTexCoord(unpack(sortDescending and ARROW_COORDS_DESCENDING or ARROW_COORDS_ASCENDING)) end
  end
end

local function onHeaderClick(self)
  if self.sort == sortKey then sortDescending = not sortDescending else sortDescending = true end
  sortKey = self.sort
  SortBattlefieldScoreData(self.sort)
  updateSortArrows()
end

-- Spaltenkopf anlegen und beschriften; die Breite folgt dem gemessenen Text samt Pfeilplatz
local function prepareHeader(index, column)
  local header = headers[index]
  if not header then
    header = textButton(frame, onHeaderClick)
    header.arrow = header:CreateTexture(nil, "OVERLAY")
    header.arrow:SetTexture(SORT_ARROW_TEXTURE)
    header.arrow:SetSize(SORT_ARROW_WIDTH, SORT_ARROW_HEIGHT)
    headers[index] = header
  end
  header.sort, header.tipKey, header.titleText = column.sort, column.label .. "_TIP", L[column.label]
  header.label:SetText(header.titleText)
  header.label:SetJustifyH("RIGHT")
  header.label:ClearAllPoints()
  header.label:SetPoint("RIGHT", header, "RIGHT", -CELL_GAP, 0)  -- bündig mit den rechtsbündigen Zahlen
  header.arrow:ClearAllPoints()
  header.arrow:SetPoint("RIGHT", header.label, "LEFT", -SORT_ARROW_GAP, 0)
  columnWidths[index] = math.max(COLUMN_WIDTH,
    math.ceil(header.label:GetStringWidth() or 0) + CELL_GAP + SORT_ARROW_GAP + SORT_ARROW_WIDTH)
  return header
end

local rankProbe = frame:CreateFontString(nil, "OVERLAY", Theme.Font("body"))
rankProbe:Hide()

local function build()
  local cols = columns()
  -- Platzspalte nach der echten Schriftbreite (Schriftgröße einstellbar), sonst wird "43." zu "4..."
  rankProbe:SetFontObject(Theme.Font("body"))
  rankProbe:SetText(RANK_SAMPLE)
  rankWidth = math.max(MIN_RANK_WIDTH, math.ceil(rankProbe:GetStringWidth() or 0) + RANK_GAP)
  for index, column in ipairs(cols) do prepareHeader(index, column) end
  local numbersWidth = columnOffset(#cols + 1)
  local width = 2 * PADDING + MARK_WIDTH + rankWidth + NAME_WIDTH + numbersWidth  -- linke Hälfte
  local summaryTop = -(PADDING + HEADER_HEIGHT)
  local top = summaryTop - SUMMARY_LINES * ROW_HEIGHT
  frame:SetSize(width + OBJECTIVES_WIDTH + MAP_WIDTH,
    PADDING * 2 + HEADER_HEIGHT * 2 + (VISIBLE_ROWS + SUMMARY_LINES) * ROW_HEIGHT + ROW_HEIGHT)
  for index, faction in ipairs({ FACTION_HORDE, FACTION_ALLIANCE }) do
    local summary = summaries[faction]
    if not summary then
      summary = CreateFrame("Frame", nil, frame)
      summary.label = summary:CreateFontString(nil, "OVERLAY", Theme.Font("body"))
      summary.label:SetPoint("LEFT", summary, "LEFT", 0, 0)
      summary.slots = {}
      summary.empty = summary:CreateFontString(nil, "OVERLAY", Theme.Font("body"))
      summary.empty:SetText(NO_CLASSES)
      summary.empty:SetTextColor(Theme.RGB("muted"))
      summaries[faction] = summary
    end
    summary:SetSize(width - 2 * PADDING, ROW_HEIGHT)
    summary:ClearAllPoints()
    summary:SetPoint("TOPLEFT", frame, "TOPLEFT", PADDING, summaryTop - (index - 1) * ROW_HEIGHT)
  end
  local chipDefs = { { value = ALL, text = L.BG_OVERVIEW_ALL, tip = "BG_OVERVIEW_ALL_TIP" },
    { value = FACTION_HORDE, text = L.THEME_HORDE, tip = "BG_OVERVIEW_HORDE_TIP" },
    { value = FACTION_ALLIANCE, text = L.THEME_ALLIANCE, tip = "BG_OVERVIEW_ALLIANCE_TIP" } }
  local chipX = -PADDING - OBJECTIVES_WIDTH - MAP_WIDTH  -- von rechts nach links, Breite folgt dem Text
  for index = #chipDefs, 1, -1 do
    local chipDef = chipDefs[index]
    local chip = chips[index] or textButton(frame, function(self) setFilter(self.value) end)
    chips[index] = chip
    if not chipUnderlines[chip] then
      local underline = chip:CreateTexture(nil, "OVERLAY")
      underline:SetHeight(CHIP_UNDERLINE_HEIGHT)
      underline:SetPoint("BOTTOMLEFT", chip, "BOTTOMLEFT", CHIP_PADDING / 2, 0)
      underline:SetPoint("BOTTOMRIGHT", chip, "BOTTOMRIGHT", -CHIP_PADDING / 2, 0)
      underline:SetColorTexture(unpack(ns.Widgets.COLORS.highlight))
      chipUnderlines[chip] = underline
    end
    chip.value, chip.tipKey, chip.titleText = chipDef.value, chipDef.tip, chipDef.text
    chip.color = function() return chip.value == filter and "accent" or "muted" end
    chip.label:SetText(chipDef.text)
    local chipWidth = (chip.label:GetStringWidth() or 0) + CHIP_PADDING
    chip:SetSize(chipWidth, HEADER_HEIGHT)
    chip:ClearAllPoints()
    chip:SetPoint("TOPRIGHT", frame, "TOPRIGHT", chipX, -PADDING)
    chipX = chipX - chipWidth
  end
  for index in ipairs(cols) do
    local header = headers[index]
    header:SetSize(columnWidths[index], HEADER_HEIGHT)
    header:ClearAllPoints()
    header:SetPoint("TOPLEFT", frame, "TOPLEFT", PADDING + MARK_WIDTH + rankWidth + NAME_WIDTH + columnOffset(index), top)
    paint(header, false)
    header:Show()
  end
  updateSortArrows()
  for index = #cols + 1, #headers do headers[index]:Hide() end
  for index = 1, VISIBLE_ROWS do
    local row = rows[index]
    if not row then
      row = CreateFrame("Frame", nil, frame)
      row.background = row:CreateTexture(nil, "BACKGROUND")
      row.background:SetAllPoints()
      row.mark = row:CreateTexture(nil, "ARTWORK")
      row.mark:SetColorTexture(Theme.RGB("gold"))
      row.rank = row:CreateFontString(nil, "OVERLAY", Theme.Font("body"))
      row.rank:SetJustifyH("RIGHT")
      row.rank:SetWordWrap(false)
      row.rank:SetTextColor(Theme.RGB("muted"))
      row.name = row:CreateFontString(nil, "OVERLAY", Theme.Font("body"))
      row.name:SetJustifyH("LEFT")
      row.cells = {}
      rows[index] = row
    end
    row:SetSize(width - 2 * PADDING, ROW_HEIGHT)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", frame, "TOPLEFT", PADDING, top - HEADER_HEIGHT - (index - 1) * ROW_HEIGHT)
    row.mark:SetHeight(ROW_HEIGHT - 2)
    row.mark:SetPoint("LEFT", row, "LEFT", 0, 0)
    row.name:SetWidth(NAME_WIDTH - PADDING)
    row.rank:SetWidth(rankWidth - 4)
    row.rank:SetPoint("LEFT", row, "LEFT", MARK_WIDTH + 2, 0)
    row.name:SetPoint("LEFT", row, "LEFT", MARK_WIDTH + rankWidth, 0)
    for cellIndex = 1, #cols do
      local cell = row.cells[cellIndex] or row:CreateFontString(nil, "OVERLAY", Theme.Font("body"))
      row.cells[cellIndex] = cell
      cell:SetWidth(columnWidths[cellIndex] - CELL_GAP)
      cell:SetJustifyH("RIGHT")
      cell:ClearAllPoints()
      cell:SetPoint("LEFT", row, "LEFT", MARK_WIDTH + rankWidth + NAME_WIDTH + columnOffset(cellIndex), 0)
    end
  end
  ownDivider:ClearAllPoints()
  ownDivider:SetPoint("TOPLEFT", frame, "TOPLEFT", PADDING, top - HEADER_HEIGHT - ROW_HEIGHT)
  ownDivider:SetSize(width - 2 * PADDING, DIVIDER_HEIGHT)
  local barWidth = OBJECTIVES_WIDTH - PADDING
  objectivesHeader:SetText(L.BG_OVERVIEW_OBJECTIVES)
  objectivesHeader:ClearAllPoints()
  objectivesHeader:SetPoint("TOPLEFT", frame, "TOPLEFT", width, -PADDING)
  objectivesEmpty:SetText(L.BG_OVERVIEW_OBJECTIVES_EMPTY)
  objectivesEmpty:ClearAllPoints()
  objectivesEmpty:SetPoint("TOPLEFT", frame, "TOPLEFT", width, top - HEADER_HEIGHT - 2)
  for index = 1, STANDING_LINES do
    local line = standingLines[index] or frame:CreateFontString(nil, "OVERLAY", Theme.Font("body"))
    standingLines[index] = line
    line:ClearAllPoints()
    line:SetPoint("TOPLEFT", frame, "TOPLEFT", width, summaryTop - (index - 1) * ROW_HEIGHT)
  end
  for index = 1, VISIBLE_ROWS do
    local bar = objectiveBars[index]
    if not bar then
      bar = ns.CaptureBar.Create(frame, { height = ROW_HEIGHT - 2, width = barWidth, share = true })
      objectiveBars[index] = bar
    end
    bar:ClearAllPoints()
    bar:SetPoint("TOPLEFT", frame, "TOPLEFT", width, top - HEADER_HEIGHT - (index - 1) * ROW_HEIGHT)
  end
  overviewMap = overviewMap or ns.BattlegroundMap.Create(frame, MAP_WIDTH - PADDING)
  overviewMap:ClearAllPoints()
  overviewMap:SetPoint("TOPLEFT", frame, "TOPLEFT", width + OBJECTIVES_WIDTH, -PADDING)
  title:SetText(L.BG_OVERVIEW_TITLE)
  note:ClearAllPoints()
  note:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", PADDING, PADDING)
end

frame:SetScript("OnMouseWheel", function(_, delta)
  offset = offset - delta
  redraw()
end)

-- Neue Werte kommen als Ereignis; nur solange die Übersicht offen ist
local events = ns.NewEventGroup()
events.Add("UPDATE_BATTLEFIELD_SCORE", nil, redraw)

function Overview.Show()
  if not isEnabled() or not Status.IsInBattleground() then return end
  build()
  setFilter(filter)
  RequestBattlefieldScoreData()
  frame:Show()
  events.SetActive(true)
  ns.RefreshTasks()
end

function Overview.Hide()
  frame:Hide()
  events.SetActive(false)
  ns.RefreshTasks()
end

function Overview.IsShown() return frame:IsShown() end

ns.Frames.Register({
  id = "battlegroundOverview", frame = frame, owner = ns.EDIT_OWNER, label = "EDIT_FRAME_BATTLEGROUND_OVERVIEW",
  available = Overview.IsAvailable,
  default = { "CENTER", "CENTER", 0, DEFAULT_OFFSET_Y },
  -- im Edit-Modus leer zeigen, damit man das Fenster greifen kann
  preview = function(on)
    if on then
      build()
      setFilter(filter)
      frame:Show()
    else
      frame:Hide()
    end
  end,
})

-- Balken der Spalte "Ziele" (Tests): { { text, colorName, logoFaction, progress } }; Hinweistext bei leerer Spalte
function Overview.Objectives()
  local list = {}
  for _, bar in ipairs(objectiveBars) do
    if bar:IsShown() then
      table.insert(list, { text = bar:GetText(), colorName = bar.colorName, logoFaction = bar.logoFaction,
        progress = bar.progressBar:GetProgress() })
    end
  end
  return list
end
-- Karte der Übersicht (Tests): BattlegroundMap-Rahmen oder nil vor dem ersten Aufbau
function Overview.Map() return overviewMap end
-- Kopf- und Fußtext (Tests): Spielstand, gezeigter Platzbereich
function Overview.StateText() return runtime._text or "" end
function Overview.RangeText() return note._text or "" end
function Overview.ObjectivesEmptyShown() return objectivesEmpty:IsShown() end
function Overview.StandingText()
  local first, second = standingLines[1], standingLines[2]
  return first and first._text or "", second and second._text or ""
end

-- Angezeigte Zeilen: { name, own, faction, rank }, eigene Zeile zuerst (für Prüfungen und Tests)
function Overview.Rows()
  local list = {}
  for index = 1, VISIBLE_ROWS do
    local entry = entryAt(index)
    if not entry then break end
    table.insert(list, { name = entry.info.name, own = entry.own, faction = entry.info.faction, rank = entry.rank })
  end
  return list
end

-- Spaltenköpfe: { sort, width, textWidth, arrow (Pfeil sichtbar), descending } (für Prüfungen und Tests)
function Overview.Headers()
  local list = {}
  for _, header in ipairs(headers) do
    if header:IsShown() then
      table.insert(list, { sort = header.sort, width = header:GetWidth(), textWidth = header.label:GetStringWidth(),
        arrow = header.arrow:IsShown(), descending = sortDescending })
    end
  end
  return list
end

-- Tastenbelegung (Bindings.xml, runOnUp): "down" zeigt, "up" verbirgt
function LevelTimer_BattlegroundOverview(keystate)
  if keystate == "down" then Overview.Show() else Overview.Hide() end
end

ns.Every(REFRESH_SECONDS, function()
  RequestBattlefieldScoreData()
  redraw()
end, function() return frame:IsShown() end)

-- Restzeiten laufen im Sekundentakt
ns.Every(OBJECTIVES_UPDATE_SECONDS, drawObjectives, function() return frame:IsShown() end)

-- Ladebildschirm: ein verlorenes Loslassen der Taste darf die Übersicht nicht stehen lassen
ns.RegisterEvent("PLAYER_ENTERING_WORLD", Overview.Hide)

ns.RegisterApply(function()
  if not isEnabled() then Overview.Hide() end
end)
