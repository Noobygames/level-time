-- Dungeon-Recap (LT-334): Fenster nach dem Endboss mit vier Reitern: Übersicht (5 Kacheln und höchstens 4 Highlights:
-- MVP, Würfelglück, Prügelknabe, schnellster Boss; alle anderen Zahlen stehen nur in den Reitern), Beute (Würfe und
-- Beute des Laufs als Zeilen mit Gegenstands-Tooltip), Gruppe (Zahlen aus dem Schadensmesser je Spieler, Porträts live
-- per SetPortraitTexture, sonst Klassensymbol) und Gegner (Boss-Zeiten, gefährlichste Gegner). Im Kopf das Porträt des
-- zuletzt besiegten Bosses, im Zwischenstand das des nächsten Bosses (Lib/CreatureModel.lua), und die Laufzeit: grün
-- mit ▲-Pfeil = schneller, rot mit ▼-Pfeil =
-- langsamer als der beste eigene Lauf derselben Instanz (Farbe nie allein). Zahlen und Auszeichnungen liefern
-- Tracking/RunMeter.lua und History/InstanceRecap.lua; fehlen die Messerzahlen (Client ohne Schadensmesser), zeigt das
-- Fenster nur, was das Journal weiß. Öffnet nach dem Endboss von selbst (Einstellung dungeonRecapAutoOpen), sonst über
-- /lt recap run, den Knopf "Recap" im Run-Fenster oder Linksklick auf den Live-Tracker; im laufenden Lauf mit dem
-- Zwischenstand (LT-405). Beute und Würfe kommen erst nach dem Kill: das Fenster rechnet
-- deshalb alle UPDATE_INTERVAL Sekunden neu, solange es offen ist. Schließen: X im Kopf oder Esc, der einzige Knopf
-- im Fuß ist "Run-Fenster" (Primär).
-- shortcut: die Gruppen-Tabelle zeigt höchstens MAX_PLAYERS Spieler (Raids: die mit dem meisten Schaden).
local _, ns = ...
local L = ns.L
local Widgets = ns.Widgets
local Theme = ns.Theme
if ns.CORE_MISSING then return end  -- veraltete Basis (Core/Bootstrap.lua)
local Format = ns.Format
local InstanceBosses = ns.InstanceBosses
local InstanceRuns = ns.InstanceRuns
local InstanceRecap = ns.InstanceRecap
local CreatureModel = ns.CreatureModel
local RunDelta = ns.RunDelta

ns.RegisterDefaults({ settings = { dungeonRecapAutoOpen = true } })

local DungeonRecapWindow = {}
ns.DungeonRecapWindow = DungeonRecapWindow

local WIDTH, HEIGHT = 640, 520
local PADDING_X, PADDING_Y = Widgets.WINDOW_PAD_X, Widgets.WINDOW_PAD_Y
local HEADER_HEIGHT = Widgets.HEADER_HEIGHT
local GAP, SMALL_GAP = Widgets.GROUP_GAP, Widgets.LINE_GAP
local CARD_PADDING = Widgets.CARD_PADDING
local PORTRAIT_SIZE = 32
local TAB_HEIGHT = 28
local RESULT_HEIGHT = 80
local SECTION_HEIGHT = 18
local FOOTER_HEIGHT = Widgets.ROW_COMPACT
local ROW_HEIGHT = Widgets.ROW_LIST
local TILE_COUNT = 5
local AWARD_COLUMNS = 2
local AWARD_HEIGHT = 48
local ICON_SIZE = 24
local AWARD_ICON_SIZE = 32
local MARK_SIZE = 16
local MAX_PLAYERS = 8
local MAX_BOSS_ROWS = 12
local MAX_MOBS = 3
local SCROLL_STEP = 40
local UPDATE_INTERVAL = 2
local SECONDS_PER_HOUR = 3600
local ROW_ALPHA = 0.25
-- Symbol, das Blizzards Forever-UI selbst nutzt (Gruppensuche, Gemeinschaften); die Gruppenleiter-Krone wäre irreführend
local MVP_TEXTURE = "Interface\\Icons\\Achievement_General_StayClassy"
local BUTTON_PADDING = Widgets.BUTTON_TEXT_PADDING
local COLUMN_COUNT = 4  -- Gruppe: Schaden, Heilung, Unterbrechungen, Tode
local BAR_COLUMNS = 2  -- davon mit Balken: Schaden und Heilung
local BAR_HEIGHT = 20
local BOSS_PORTRAITS = 8  -- Porträts nur in den ersten Bosszeilen
local DIFF_BAR_WIDTH = 64
local MOB_BAR_WIDTH = 200

local TAB_OVERVIEW, TAB_LOOT, TAB_GROUP, TAB_ENEMIES = "overview", "loot", "group", "enemies"
local TABS = {
  { id = TAB_OVERVIEW, label = "DUNGEON_RECAP_TAB_OVERVIEW" },
  { id = TAB_LOOT, label = "DUNGEON_RECAP_TAB_LOOT" },
  { id = TAB_GROUP, label = "DUNGEON_RECAP_TAB_GROUP" },
  { id = TAB_ENEMIES, label = "DUNGEON_RECAP_TAB_ENEMIES" },
}

-- Highlights der Übersicht in Anzeigereihenfolge: Symbol, Schlüssel der Texte, Wertformat ("time" | "number" | "count";
-- ohne kind nur der Name). Schaden, Heilung, Unterbrechungen, Tode und Gegner stehen nur in den Reitern.
local MVP = "mvp"
local HIGHLIGHT_ORDER = { MVP, InstanceRecap.LOOT_LUCK, InstanceRecap.TANK, InstanceRecap.FASTEST_BOSS }
local HIGHLIGHTS = {
  [MVP] = { icon = MVP_TEXTURE, key = "MVP" },
  [InstanceRecap.LOOT_LUCK] = { icon = "Interface\\Buttons\\UI-GroupLoot-Dice-Up", key = "LOOT_LUCK", kind = "count" },
  [InstanceRecap.TANK] = { icon = "Interface\\Icons\\INV_Shield_06", key = "TANK", kind = "number" },
  [InstanceRecap.FASTEST_BOSS] = { icon = "Interface\\Icons\\INV_Misc_PocketWatch_01", key = "FASTEST", kind = "time" },
}

local state = { characterKey = nil, time = nil, tab = TAB_OVERVIEW }

local function colored(colorName, text)
  return Theme.Hex(colorName) .. text .. "|r"
end

local function classColored(class, text)
  local color = Theme.ClassColor(class)
  if not color then return text end
  return string.format("|cff%02x%02x%02x%s|r", math.floor(color[1] * 255 + 0.5), math.floor(color[2] * 255 + 0.5),
    math.floor(color[3] * 255 + 0.5), text)
end

-- Pfeil und Text in der Farbe der Abweichung (RunDelta): weniger = besser (blau ▲), mehr = schlechter (orange ▼)
local function deviation(delta, text)
  return RunDelta.Decorate(delta, text)
end

---------------------------------------------------------------------------
-- Rahmen und Kopf
---------------------------------------------------------------------------
local panelName = ns.GlobalName("DungeonRecap")
local panel = Widgets.CreatePanel(panelName, 0.95)
panel:SetSize(WIDTH, HEIGHT)
panel:SetPoint("CENTER", 0, 40)
panel:SetFrameStrata("DIALOG")
panel:SetScript("OnDragStart", panel.StartMoving)
panel:SetScript("OnDragStop", panel.StopMovingOrSizing)
panel:Hide()
table.insert(UISpecialFrames, panelName)  -- mit ESC schließen

-- Kopf 40 wie im Klickdummy: Porträt, Instanzname (Auslassung), darunter was passiert ist; ganz rechts X
local header = Widgets.CreateWindowHeader(panel, "")
local bossPortrait = CreatureModel.Create(header, PORTRAIT_SIZE)
bossPortrait:SetPoint("LEFT", PADDING_X - SMALL_GAP, 0)
header.title:ClearAllPoints()
header.title:SetPoint("TOPLEFT", bossPortrait, "TOPRIGHT", GAP, 0)
header.title:SetPoint("RIGHT", header.close, "LEFT", -GAP, 0)
header.title:SetJustifyH("LEFT")
header.title:SetWordWrap(false)
local infoText = panel:CreateFontString(nil, "OVERLAY", Theme.Font("small"))
infoText:SetPoint("BOTTOMLEFT", bossPortrait, "BOTTOMRIGHT", GAP, 0)
infoText:SetPoint("RIGHT", header.close, "LEFT", -GAP, 0)
infoText:SetJustifyH("LEFT")
infoText:SetWordWrap(false)

-- Ergebnisleiste auf jedem Reiter: Laufzeit, Marke ("Bestzeit" / "läuft") und Abstand links, fünf Kernwerte rechts
local resultBar = CreateFrame("Frame", nil, panel)
resultBar:SetPoint("TOPLEFT", 0, -HEADER_HEIGHT)
resultBar:SetSize(WIDTH, RESULT_HEIGHT)
local durationText = resultBar:CreateFontString(nil, "OVERLAY", Theme.Font("huge"))
durationText:SetPoint("TOPLEFT", PADDING_X, -CARD_PADDING)
durationText:SetTextColor(unpack(Theme.COLORS.text))
local badge = Widgets.CreateOutlineBadge(resultBar)  -- Marke mit 1-px-Rahmen in der Farbe des Textes
badge:SetPoint("LEFT", durationText, "RIGHT", GAP, 0)
local deltaText = resultBar:CreateFontString(nil, "OVERLAY", Theme.Font("title"))
deltaText:SetPoint("TOPLEFT", durationText, "BOTTOMLEFT", 0, -SMALL_GAP)
deltaText:SetJustifyH("LEFT")
local resultLine = resultBar:CreateTexture(nil, "ARTWORK")
resultLine:SetColorTexture(Theme.RGB("divider"))
resultLine:SetPoint("BOTTOMLEFT")
resultLine:SetPoint("BOTTOMRIGHT")
resultLine:SetHeight(1)

local refresh
local tabButtons = {}
for index, tab in ipairs(TABS) do
  local button = Widgets.CreateTab(panel, "GameFontNormal", function()
    state.tab = tab.id
    refresh()
  end)
  button.id, button.labelKey = tab.id, tab.label
  tabButtons[index] = button
end

local TABS_TOP = HEADER_HEIGHT + RESULT_HEIGHT

local body = Widgets.CreateScrollArea(panel, { step = SCROLL_STEP, keepInRange = true })
body:SetPoint("TOPLEFT", PADDING_X, -TABS_TOP - TAB_HEIGHT - GAP)
body:SetPoint("BOTTOMRIGHT", -PADDING_X, PADDING_Y + FOOTER_HEIGHT + GAP)
local BODY_WIDTH = WIDTH - 2 * PADDING_X
local content = CreateFrame("Frame", nil, body)
content:SetSize(BODY_WIDTH, 1)
body:SetScrollChild(content)

local function createPage()
  local page = CreateFrame("Frame", nil, content)
  page:SetPoint("TOPLEFT")
  page:SetSize(BODY_WIDTH, 1)
  return page
end
local pages = { [TAB_OVERVIEW] = createPage(), [TAB_LOOT] = createPage(), [TAB_GROUP] = createPage(),
  [TAB_ENEMIES] = createPage() }

-- Fuß: nur "Run-Fenster" (Primärknopf rechts unten); Schließen übernehmen X und Esc
local runsButton = Widgets.CreateButton(panel, 80, FOOTER_HEIGHT, function()
  ns.InstanceRunWindow.Show(state.characterKey, state.time)
end)
runsButton:SetPoint("BOTTOMRIGHT", -PADDING_X, PADDING_Y)
runsButton:SetPrimary(true)
Widgets.AttachTooltip(runsButton, function() return L.DUNGEON_RECAP_RUNS end, function() return L.DUNGEON_RECAP_RUNS_TIP end)

local function fitButton(button, text)
  button:SetText(text)
  button:SetWidth(button:GetTextWidth() + BUTTON_PADDING)
end

---------------------------------------------------------------------------
-- Zeilen und Texte
---------------------------------------------------------------------------
local function createText(parent, fontObject, justify)
  local text = parent:CreateFontString(nil, "OVERLAY", fontObject)
  text:SetJustifyH(justify or "LEFT")
  text:SetWordWrap(false)
  return text
end

-- Abschnittskopf über die ganze Breite der Seite
local function createSection(page)
  local section = Widgets.CreateSectionHeader(page)
  section:SetPoint("TOPLEFT")
  section:SetPoint("TOPRIGHT")
  return section
end

local function placeSection(section, top)
  section:ClearAllPoints()
  section:SetPoint("TOPLEFT", 0, -top)
  section:SetPoint("TOPRIGHT", 0, -top)
end

-- Listenzeile mit Hover (Widgets.CreateListRow) und Streifen; row.text ist der Name
local function createRow(page, index, top)
  local row = Widgets.CreateListRow(page, ROW_HEIGHT)
  row:SetWidth(BODY_WIDTH)
  row:SetPoint("TOPLEFT", 0, -top - (index - 1) * ROW_HEIGHT)
  local stripe = row:CreateTexture(nil, "BACKGROUND")
  stripe:SetDrawLayer("BACKGROUND", -1)
  stripe:SetAllPoints()
  stripe:SetColorTexture(0, 0, 0, index % 2 == 0 and 0 or ROW_ALPHA)
  row.text:SetWordWrap(false)
  return row
end

-- Spalten nach Inhalt: jede Spalte so breit wie ihr breitester Text; cellsOf(row) liefert die Zellen einer Zeile
local function fitColumns(rows, columnCount, cellOf)
  for column = 1, columnCount do
    local cells = {}
    for _, row in ipairs(rows) do cells[#cells + 1] = cellOf(row, column) end
    local width = Widgets.WidestText(cells)
    for _, cell in ipairs(cells) do cell:SetWidth(width) end
  end
end

-- Kernwert in der Ergebnisleiste (Beschriftung, Wert, Zusatz); x und Breite setzt layoutResult
local function createTile(index)
  local tile = CreateFrame("Frame", nil, resultBar)
  tile:EnableMouse(true)
  tile:SetPoint("TOP", 0, -CARD_PADDING)
  tile:SetHeight(RESULT_HEIGHT - 2 * CARD_PADDING)
  tile.label = createText(tile, "GameFontHighlightSmall")
  tile.label:SetTextColor(Theme.RGB("labelText"))
  tile.label:SetPoint("TOPLEFT", GAP, 0)
  tile.label:SetPoint("RIGHT", -SMALL_GAP, 0)
  tile.value = createText(tile, "GameFontHighlight")
  tile.value:SetPoint("TOPLEFT", tile.label, "BOTTOMLEFT", 0, -SMALL_GAP)
  tile.value:SetPoint("RIGHT", -SMALL_GAP, 0)
  tile.note = createText(tile, "GameFontHighlightSmall")
  tile.note:SetPoint("TOPLEFT", tile.value, "BOTTOMLEFT", 0, -SMALL_GAP)
  tile.note:SetPoint("RIGHT", -SMALL_GAP, 0)
  if index > 1 then
    tile.separator = tile:CreateTexture(nil, "ARTWORK")
    tile.separator:SetColorTexture(Theme.RGB("divider"))
    tile.separator:SetPoint("TOPLEFT")
    tile.separator:SetPoint("BOTTOMLEFT")
    tile.separator:SetWidth(1)
  end
  Widgets.AttachTruncatedTooltip(tile, tile.note)
  return tile
end

local tiles = {}
for index = 1, TILE_COUNT do tiles[index] = createTile(index) end

-- Zeitachse der Übersicht (UI/RunTimeline.lua) unter ihrer Überschrift
local axisTitle = createSection(pages[TAB_OVERVIEW])
local timeline = ns.RunTimeline.Create(pages[TAB_OVERVIEW], BODY_WIDTH)
local AXIS_TOP = SECTION_HEIGHT + SMALL_GAP
local TIMELINE_HEIGHT = AXIS_TOP + ns.RunTimeline.HEIGHT

local awardsTitle = createSection(pages[TAB_OVERVIEW])
awardsTitle:ClearAllPoints()
awardsTitle:SetPoint("TOPLEFT", 0, -TIMELINE_HEIGHT - GAP)
awardsTitle:SetPoint("TOPRIGHT", 0, -TIMELINE_HEIGHT - GAP)
local AWARDS_TOP = TIMELINE_HEIGHT + GAP + SECTION_HEIGHT + SMALL_GAP

local function createAwardRow(index)
  local page = pages[TAB_OVERVIEW]
  local row = CreateFrame("Frame", nil, page, "BackdropTemplate")
  local width = (BODY_WIDTH - (AWARD_COLUMNS - 1) * GAP) / AWARD_COLUMNS
  row:SetSize(width, AWARD_HEIGHT)
  local column, line = (index - 1) % AWARD_COLUMNS, math.floor((index - 1) / AWARD_COLUMNS)
  row:SetPoint("TOPLEFT", column * (width + GAP), -AWARDS_TOP - line * (AWARD_HEIGHT + SMALL_GAP))
  Theme.RegisterCard(row)
  row:EnableMouse(true)
  row.icon = row:CreateTexture(nil, "ARTWORK")
  row.icon:SetSize(AWARD_ICON_SIZE, AWARD_ICON_SIZE)
  row.icon:SetPoint("LEFT", GAP, 0)
  row.label = createText(row, "GameFontHighlightSmall")
  row.label:SetTextColor(Theme.RGB("labelText"))
  row.label:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", GAP, 0)
  row.label:SetPoint("RIGHT", -GAP, 0)
  row.text = createText(row, "GameFontHighlight")
  row.text:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", GAP, 0)
  row.text:SetPoint("RIGHT", -GAP, 0)
  Widgets.AttachTooltip(row, function() return row.tipTitle end, function() return row.tipText end)
  return row
end
local awardRows = {}

-- Hinweis "kein Schadensmesser": wichtig, also nicht grau
local noDataText = createText(pages[TAB_OVERVIEW], "GameFontHighlight")
noDataText:SetWordWrap(true)

-- Reiter Beute: eine Liste, je Gegenstand eine Zeile (UI/RunLootList.lua)
local lootList = ns.RunLootList.Create(pages[TAB_LOOT], BODY_WIDTH)

-- Reiter Gruppe: Kopfzeile und Spielerzeilen
local function createColumns(row, headerStyle)
  local font = headerStyle and "GameFontNormalSmall" or "GameFontHighlight"
  row.cells = {}
  -- rechts nach links: Tode, Unterbr., Heilung, Schaden; die Breite setzt fitColumns nach dem Inhalt
  local previous
  for index = 1, COLUMN_COUNT do
    local cell = createText(row, font, "RIGHT")
    if previous then cell:SetPoint("RIGHT", previous, "LEFT", -GAP, 0) else cell:SetPoint("RIGHT", -GAP, 0) end
    row.cells[COLUMN_COUNT + 1 - index] = cell
    previous = cell
  end
  row.name = createText(row, font)
  row.name:SetPoint("LEFT", headerStyle and GAP or (3 * GAP + MARK_SIZE + ICON_SIZE), 0)
  row.name:SetPoint("RIGHT", row.cells[1], "LEFT", -GAP, 0)
end

local groupHeader = CreateFrame("Frame", nil, pages[TAB_GROUP])
groupHeader:SetSize(BODY_WIDTH, TAB_HEIGHT)
groupHeader:SetPoint("TOPLEFT")
createColumns(groupHeader, true)
groupHeader:EnableMouse(true)
-- Erklärung der Zahlen als Tooltip an den Spaltenköpfen statt dauerhaft im Fenster
Widgets.AttachTooltip(groupHeader, function() return L.DUNGEON_RECAP_TAB_GROUP end,
  function() return L.DUNGEON_RECAP_GROUP_NOTE end)
local playerRows = {}
local groupNote = createText(pages[TAB_GROUP], "GameFontHighlight")
groupNote:SetWordWrap(true)
groupNote:SetWidth(BODY_WIDTH)

local function createPlayerRow(index)
  local row = createRow(pages[TAB_GROUP], index, TAB_HEIGHT)
  row.text:Hide()
  createColumns(row, false)
  row.mark = CreateFrame("Frame", nil, row)  -- MVP-Symbol mit eigenem Tooltip
  row.mark:SetSize(MARK_SIZE, MARK_SIZE)
  row.mark:SetPoint("LEFT", GAP, 0)
  row.mark:EnableMouse(true)
  row.mark.icon = row.mark:CreateTexture(nil, "ARTWORK")
  row.mark.icon:SetAllPoints()
  Widgets.SetIcon(row.mark.icon, MVP_TEXTURE, MARK_SIZE)
  Widgets.AttachTooltip(row.mark, function() return L.DUNGEON_RECAP_AWARD_MVP end,
    function() return L.DUNGEON_RECAP_AWARD_MVP_TIP end)
  row.portrait = row:CreateTexture(nil, "ARTWORK")
  row.portrait:SetSize(ICON_SIZE, ICON_SIZE)
  row.portrait:SetPoint("LEFT", 2 * GAP + MARK_SIZE, 0)
  Widgets.AttachTruncatedTooltip(row, row.name)
  -- Balken hinter Schaden und Heilung (Füllung divider, Anteil am besten Wert der Gruppe)
  row.bars = {}
  for column = 1, BAR_COLUMNS do
    row.bars[column] = row:CreateTexture(nil, "ARTWORK")
    row.bars[column]:SetColorTexture(Theme.RGB("divider"))
    row.bars[column]:SetHeight(BAR_HEIGHT)
  end
  playerRows[index] = row
  return row
end

-- Reiter Gegner: Bosse (Split und Abstand zur Bestzeit), darunter die gefährlichsten Gegner
local bossesTitle = createSection(pages[TAB_ENEMIES])
local mobsTitle = createSection(pages[TAB_ENEMIES])
local mobRows, bossRows = {}, {}

-- withFirst: Boss-Zeile mit Porträt, Split und Abstand samt Balken; sonst Gegner-Zeile mit Schaden auf einem Balken
local function createListRow(rows, index, top, withFirst)
  local row = createRow(pages[TAB_ENEMIES], index, top)
  row.name = row.text
  row.second = createText(row, "GameFontHighlight", "RIGHT")
  row.second:SetPoint("RIGHT", -GAP, 0)
  local nameRight, nameLeft = row.second, GAP
  if withFirst then
    row.barBack = row:CreateTexture(nil, "ARTWORK")  -- Abstand als Balken: links blau = schneller, rechts orange = langsamer
    row.barBack:SetColorTexture(Theme.RGB("surface"))
    row.barBack:SetSize(DIFF_BAR_WIDTH, BAR_HEIGHT / 2)
    row.barBack:SetPoint("RIGHT", -GAP, 0)
    row.barFill = row:CreateTexture(nil, "ARTWORK", nil, 1)
    row.barFill:SetHeight(BAR_HEIGHT / 2)
    row.barMid = row:CreateTexture(nil, "ARTWORK", nil, 2)
    row.barMid:SetColorTexture(Theme.RGB("border"))
    row.barMid:SetSize(1, ROW_HEIGHT / 2)
    row.barMid:SetPoint("CENTER", row.barBack, "CENTER")
    row.second:ClearAllPoints()
    row.second:SetPoint("RIGHT", row.barBack, "LEFT", -GAP, 0)
    row.first = createText(row, "GameFontHighlight", "RIGHT")
    row.first:SetPoint("RIGHT", row.second, "LEFT", -GAP, 0)
    nameRight = row.first
    if index <= BOSS_PORTRAITS then
      row.portrait = CreatureModel.Create(row, ICON_SIZE)
      row.portrait:SetPoint("LEFT", GAP, 0)
      nameLeft = 2 * GAP + ICON_SIZE
    end
  else
    row.bar = row:CreateTexture(nil, "ARTWORK")  -- Schaden auf einem Balken (Füllung divider, Anteil am größten Wert)
    row.bar:SetColorTexture(Theme.RGB("divider"))
    row.bar:SetHeight(BAR_HEIGHT)
    row.bar:SetPoint("RIGHT", -GAP, 0)
    row.second:SetWidth(MOB_BAR_WIDTH - GAP)
    row.second:SetPoint("RIGHT", -GAP - GAP / 2, 0)
  end
  row.name:ClearAllPoints()
  row.name:SetPoint("LEFT", nameLeft, 0)
  row.name:SetPoint("RIGHT", nameRight, "LEFT", -GAP, 0)
  Widgets.AttachTruncatedTooltip(row, row.name)
  rows[index] = row
  return row
end

---------------------------------------------------------------------------
-- Daten
---------------------------------------------------------------------------
local function lastBossID(record)
  local lastID
  for id in string.gmatch(record.bosses or "", "%d+") do lastID = tonumber(id) end
  return lastID
end

-- Nächster Boss wie im Live-Tracker: der erste unbesiegte Boss der Bossliste, ohne Rare
local function nextBossID(record)
  local killed = InstanceBosses.Killed(record)
  for _, id in ipairs(InstanceBosses.RunList(record) or {}) do
    if not killed[id] and not InstanceBosses.IsRare(id) then return id end
  end
end

local function isRunning(record)
  return record.isCurrent and not InstanceRuns.IsCompleted(record)
end

local function findRecord(records, time)
  for index, record in ipairs(records) do
    if record.time == time then return record, index end
  end
end

local function latestCompleted(records)
  for index, record in ipairs(records) do
    if InstanceRuns.IsCompleted(record) then return record, index end
  end
end

-- Kernwerte rechts neben Zeit und Abstand: so breit, wie die Leiste nach dem linken Block noch Platz hat
local function layoutResult()
  local left = math.max(durationText:GetStringWidth() + (badge:IsShown() and badge:GetWidth() + GAP or 0),
    deltaText:GetStringWidth() or 0)
  local start = PADDING_X + left + 2 * GAP
  local width = (WIDTH - PADDING_X - start) / TILE_COUNT
  for index, tile in ipairs(tiles) do
    tile:SetWidth(width)
    tile:ClearAllPoints()
    tile:SetPoint("TOPLEFT", resultBar, "TOPLEFT", start + (index - 1) * width, -CARD_PADDING)
  end
end

-- Kopf (Instanz, was passiert ist) und Ergebnisleiste (Zeit, Marke, Abstand); layoutResult setzt die Kernwerte daneben
local function fillHeader(record, records, index)
  local running = isRunning(record)
  local lastID = lastBossID(record)
  local portraitID, what = lastID, nil
  if running then
    -- Zwischenstand: Porträt des nächsten Bosses (sonst des letzten), dazu der Fortschritt
    portraitID = nextBossID(record) or lastID
    local progress = InstanceBosses.ProgressText(record)
    if progress then what = string.format(L.DUNGEON_RECAP_PROGRESS, progress) end
  elseif lastID and InstanceBosses.Name(lastID) then
    what = string.format(L.DUNGEON_RECAP_KILLED, InstanceBosses.Name(lastID))
  end
  CreatureModel.Set(bossPortrait, portraitID and InstanceBosses.NpcID(portraitID))
  header:SetTitle(record.name or "?")
  -- ein beendeter, noch offener Lauf (Recap nach dem Endboss) ist abgeschlossen, nicht "läuft"
  local status = InstanceRuns.IsCompleted(record) and colored("good", L.DUNGEON_RUNS_STATUS_DONE)
    or ns.InstanceRunWindow.StatusText(record)
  local info = string.format(L.DUNGEON_RUNS_INFO, date(L.DATE_FORMAT, record.time), record.level or "?", status)
  if record.groupSize then info = info .. " · " .. string.format(L.DUNGEON_RECAP_GROUP_SIZE, record.groupSize) end
  infoText:SetText(what and (what .. " · " .. info) or info)
  durationText:SetText(Format.Duration(InstanceRuns.Seconds(record)))
  local delta = InstanceRecap.TimeDelta(records, index)
  if delta then
    deltaText:SetText(deviation(delta, string.format(L.DUNGEON_RUN_VS_BEST, Format.SignedDuration(delta))))
  elseif InstanceRuns.Reference(records, index, InstanceRuns.BEST) then
    deltaText:SetText("")  -- abgebrochen oder noch ohne gemeinsamen Boss: kein Vergleich
  else
    deltaText:SetText(colored("muted", L.DUNGEON_RECAP_FIRST_RUN))
  end
  -- Marke: läuft (Gold) oder neue Bestzeit (Blau wie ein schnellerer Abstand)
  local badgeColor = running and "accent" or (delta and delta < 0) and "info" or nil
  badge:SetShown(badgeColor ~= nil)
  if badgeColor then
    badge:SetBadge(badgeColor, running and L.DUNGEON_RUNS_STATUS_RUNNING or L.DUNGEON_RUNS_BADGE_BEST)
  end
  layoutResult()
end

local function setTile(index, label, value, note)
  local tile = tiles[index]
  tile.label:SetText(L[label])
  tile.value:SetText(value)
  tile.note:SetText(note or "")
end

local function fillTiles(record, records, index)
  local counters = record.counters or {}
  local rate = (record.seconds or 0) > 0 and (record.xp or 0) * SECONDS_PER_HOUR / record.seconds or 0
  local rares = InstanceBosses.RaresKilled(record)
  local nextID = isRunning(record) and nextBossID(record)
  local bossNote = nextID and string.format(L.DUNGEON_RECAP_NEXT_BOSS, InstanceBosses.Name(nextID) or "?")
    or (rares > 0 and colored("accent", string.format(L.DUNGEON_RUNS_RARES, rares)) or nil)
  setTile(1, "DUNGEON_RUNS_TILE_BOSSES", InstanceBosses.ProgressText(record) or "-", bossNote)
  local reference = InstanceRuns.Reference(records, index, InstanceRuns.BEST)
  local deathsNote
  if reference and reference.counters and reference.counters.deaths then
    local difference = (counters.deaths or 0) - reference.counters.deaths
    deathsNote = deviation(difference, string.format(L.DUNGEON_RECAP_VS_BEST_COUNT, string.format("%+d", difference)))
  end
  setTile(2, "DUNGEON_RUNS_TILE_DEATHS", tostring(counters.deaths or 0), deathsNote)
  setTile(3, "DUNGEON_RUNS_TILE_KILLS", tostring(counters.kills or 0))
  setTile(4, "DUNGEON_RUNS_TILE_XP", Format.Number(record.xp or 0), string.format(L.DUNGEON_RUNS_XP_PER_HOUR, Format.Number(rate)))
  setTile(5, "DUNGEON_RUNS_TILE_MONEY", counters.money and Format.Money(counters.money) or "-")
end

local function awardValue(award, value)
  if award.kind == "time" then return Format.Duration(value) end
  if award.kind == "number" then return Format.Number(value) end
  return tostring(value)
end

-- Die höchstens 4 Highlights in Anzeigereihenfolge: { id, who, class, value }
local function highlights(record, loot)
  local players = InstanceRecap.Players(record)
  local byID = {}
  for _, entry in ipairs(InstanceRecap.Awards(record, loot)) do byID[entry.id] = entry end
  local mvp = InstanceRecap.Mvp(players)
  if mvp then
    for _, player in ipairs(players) do
      if player.name == mvp then byID[MVP] = { id = MVP, who = mvp, class = player.class } end
    end
  end
  local list = {}
  for _, id in ipairs(HIGHLIGHT_ORDER) do list[#list + 1] = byID[id] end
  return list
end

-- Zeitachse der Übersicht: dieser Lauf gegen die Bestzeit (nummerierte Bossmarken wie im Run-Fenster)
local function fillTimeline(record, records, index)
  axisTitle:SetText(L.DUNGEON_RUNS_AXIS)
  local reference = InstanceRuns.Reference(records, index, InstanceRuns.BEST)
  timeline:Set(record, reference, L.DUNGEON_RUNS_COMPARE_BEST, ns.InstanceRunWindow.BossOrder(record), 0, AXIS_TOP)
end

local function fillAwards(record, loot)
  local awards = highlights(record, loot)
  for index, entry in ipairs(awards) do
    local row = awardRows[index] or createAwardRow(index)
    awardRows[index] = row
    local def = HIGHLIGHTS[entry.id]
    row.icon:SetTexture(def.icon)
    row.label:SetText(L["DUNGEON_RECAP_AWARD_" .. def.key])
    local who = classColored(entry.class, entry.who)
    row.text:SetText(def.kind and string.format(L["DUNGEON_RECAP_VALUE_" .. def.key], who, awardValue(def, entry.value)) or who)
    row.tipTitle, row.tipText = L["DUNGEON_RECAP_AWARD_" .. def.key], L["DUNGEON_RECAP_AWARD_" .. def.key .. "_TIP"]
    row:Show()
  end
  for index = #awards + 1, #awardRows do awardRows[index]:Hide() end
  local lines = math.ceil(#awards / AWARD_COLUMNS)
  awardsTitle:SetText(L.DUNGEON_RECAP_AWARDS)
  awardsTitle:SetShown(#awards > 0)
  noDataText:ClearAllPoints()
  noDataText:SetPoint("TOPLEFT", 0, -AWARDS_TOP - lines * (AWARD_HEIGHT + SMALL_GAP))
  noDataText:SetWidth(BODY_WIDTH)
  noDataText:SetText(ns.RunMeter.IsAvailable() and "" or L.DUNGEON_RECAP_NO_METER)
  noDataText:SetShown(not ns.RunMeter.IsAvailable())
  return AWARDS_TOP + lines * (AWARD_HEIGHT + SMALL_GAP) + (noDataText:GetStringHeight() or 0)
end

-- Beute: eine Liste aller Würfe und Gegenstände; Rückgabe: Höhe
local function fillLoot(loot)
  local bottom = lootList:Set(loot, Format.NameWithoutRealm(state.characterKey), 0, 0)
  return math.max(bottom, TAB_HEIGHT)
end

-- Gruppen-Einheit mit diesem Kurznamen (für das Porträt) oder nil
local function unitOfName(name)
  local short = Format.NameWithoutRealm(name)
  local units = { "player" }
  for number = 1, math.max(GetNumGroupMembers and GetNumGroupMembers() or 0, 5) do
    units[#units + 1] = (IsInRaid and IsInRaid()) and ("raid" .. number) or ("party" .. number)
  end
  for _, unit in ipairs(units) do
    if UnitExists(unit) then
      local unitName = UnitName(unit)
      if not ns.IsSecret(unitName) and unitName == short then return unit end
    end
  end
end

local function setPortrait(row, player)
  local unit = unitOfName(player.name)
  row.portrait:SetTexCoord(0, 1, 0, 1)
  if unit and SetPortraitTexture then
    SetPortraitTexture(row.portrait, unit)
    row.portrait:Show()
    return
  end
  Widgets.SetClassIcon(row.portrait, player.class)
end

local function fillGroup(record)
  local players = InstanceRecap.Players(record)
  local mvp = InstanceRecap.Mvp(players)
  groupHeader.name:SetText(L.DUNGEON_RECAP_COLUMN_PLAYER)
  groupHeader.cells[1]:SetText(L.DUNGEON_RECAP_COLUMN_DAMAGE)
  groupHeader.cells[2]:SetText(L.DUNGEON_RECAP_COLUMN_HEALING)
  groupHeader.cells[3]:SetText(L.DUNGEON_RECAP_COLUMN_INTERRUPTS)
  groupHeader.cells[4]:SetText(L.DUNGEON_RECAP_COLUMN_DEATHS)
  local shown = math.min(#players, MAX_PLAYERS)
  local rows = { groupHeader }
  for index = 1, shown do
    local player = players[index]
    local row = playerRows[index] or createPlayerRow(index)
    row.name:SetText(classColored(player.class, player.name))
    row.mark:SetShown(player.name == mvp)
    row.cells[1]:SetText(Format.Number(player.damage))
    row.cells[2]:SetText(Format.Number(player.healing))
    row.cells[3]:SetText(tostring(player.interrupts))
    row.cells[4]:SetText(player.deaths > 0 and colored("bad", tostring(player.deaths)) or "0")
    setPortrait(row, player)
    row:Show()
    rows[#rows + 1] = row
  end
  for index = shown + 1, #playerRows do playerRows[index]:Hide() end
  fitColumns(rows, COLUMN_COUNT, function(row, column) return row.cells[column] end)
  local best = { 0, 0 }
  for index = 1, shown do
    best[1], best[2] = math.max(best[1], players[index].damage), math.max(best[2], players[index].healing)
  end
  for index = 1, shown do
    local row, player = playerRows[index], players[index]
    for column, value in ipairs({ player.damage, player.healing }) do
      local cell, bar = row.cells[column], row.bars[column]
      bar:ClearAllPoints()
      bar:SetPoint("RIGHT", cell, "RIGHT", GAP / 2, 0)
      bar:SetWidth(math.max(1, (cell:GetWidth() + GAP) * (best[column] > 0 and value / best[column] or 0)))
      bar:SetShown(value > 0)
    end
  end
  groupNote:ClearAllPoints()
  groupNote:SetPoint("TOPLEFT", 0, -TAB_HEIGHT - shown * ROW_HEIGHT - GAP)
  groupNote:SetText(shown > 0 and "" or L.DUNGEON_RECAP_NO_METER)
  return TAB_HEIGHT + shown * ROW_HEIGHT + GAP + (groupNote:GetStringHeight() or 0)
end

-- Abstand als Balken: nach links (schneller, info) oder rechts (langsamer, warning), Länge nach dem größten Abstand
local function setDiffBar(row, difference, maxDifference)
  row.barBack:SetShown(difference ~= nil)
  row.barMid:SetShown(difference ~= nil)
  row.barFill:SetShown(difference ~= nil and difference ~= 0)
  if not difference or difference == 0 then return end
  row.barFill:ClearAllPoints()
  row.barFill:SetPoint(difference < 0 and "RIGHT" or "LEFT", row.barBack, "CENTER")
  row.barFill:SetWidth(math.max(1, DIFF_BAR_WIDTH / 2 * math.abs(difference) / maxDifference))
  row.barFill:SetColorTexture(Theme.RGB(RunDelta.ColorName(difference)))
end

local function fillEnemies(record, records, index)
  -- Bosse in Kill-Reihenfolge mit Zeit und Abstand zum besten anderen Lauf
  local splits = InstanceRuns.Splits(record)
  local reference = InstanceRuns.Reference(records, index, InstanceRuns.BEST)
  local referenceSplits = reference and InstanceRuns.Splits(reference) or {}
  local order = {}
  for id in string.gmatch(record.bosses or "", "%d+") do order[#order + 1] = tonumber(id) end
  local bossCount = math.min(#order, MAX_BOSS_ROWS)
  placeSection(bossesTitle, 0)
  bossesTitle:SetText(L.DUNGEON_RECAP_BOSSES)
  local bossesTop = SECTION_HEIGHT + SMALL_GAP
  local shownBosses = {}
  local maxDifference = 1
  for position = 1, bossCount do
    local id = order[position]
    if splits[id] and referenceSplits[id] then maxDifference = math.max(maxDifference, math.abs(splits[id] - referenceSplits[id])) end
  end
  for position = 1, bossCount do
    local id = order[position]
    local row = bossRows[position] or createListRow(bossRows, position, bossesTop, true)
    local rareTag = InstanceBosses.IsRare(id) and (" " .. colored("accent", L.DUNGEON_RECAP_RARE)) or ""
    row.name:SetText((InstanceBosses.Name(id) or "?") .. rareTag)
    row.first:SetText(splits[id] and Format.Duration(splits[id]) or "")
    local difference = splits[id] and referenceSplits[id] and (splits[id] - referenceSplits[id])
    row.second:SetText(difference and deviation(difference, Format.SignedDuration(difference)) or "")
    if row.portrait then CreatureModel.Set(row.portrait, InstanceBosses.NpcID(id)) end
    setDiffBar(row, difference, maxDifference)
    row:Show()
    shownBosses[position] = row
  end
  for position = bossCount + 1, #bossRows do bossRows[position]:Hide() end
  fitColumns(shownBosses, 2, function(row, column) return column == 1 and row.first or row.second end)

  local mobs = InstanceRecap.Mobs(record)
  local mobCount = math.min(#mobs, MAX_MOBS)
  local maxDamage = 1
  for position = 1, mobCount do maxDamage = math.max(maxDamage, mobs[position].damage) end
  local mobsTitleTop = bossesTop + bossCount * ROW_HEIGHT + GAP
  placeSection(mobsTitle, mobsTitleTop)
  mobsTitle:SetText(L.DUNGEON_RECAP_MOBS
    .. (mobCount == 0 and (" " .. colored("muted", L.DUNGEON_RECAP_NO_DATA)) or ""))
  local mobsTop = mobsTitleTop + SECTION_HEIGHT + SMALL_GAP
  for position = 1, mobCount do
    local row = mobRows[position] or createListRow(mobRows, position, mobsTop, false)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", 0, -mobsTop - (position - 1) * ROW_HEIGHT)
    row.name:SetText(mobs[position].name)
    row.second:SetText(string.format(L.DUNGEON_RECAP_VALUE_MOB_DAMAGE, Format.Number(mobs[position].damage)))
    row.bar:SetWidth(math.max(1, MOB_BAR_WIDTH * mobs[position].damage / maxDamage))
    row:Show()
  end
  for position = mobCount + 1, #mobRows do mobRows[position]:Hide() end
  return mobsTop + mobCount * ROW_HEIGHT
end

---------------------------------------------------------------------------
-- Gesamtstand
---------------------------------------------------------------------------
local function showPage(id, height)
  for pageID, page in pairs(pages) do page:SetShown(pageID == id) end
  content:SetHeight(math.max(1, height))
end

refresh = function()
  if not state.characterKey then return end
  local records = ns.History.GetInstanceLog(state.characterKey)
  local record, index = findRecord(records, state.time)
  if not record then record, index = latestCompleted(records) end
  if not record then return end
  state.time = record.time
  fillHeader(record, records, index)
  fillTiles(record, records, index)
  fitButton(runsButton, L.DUNGEON_RECAP_RUNS)
  local previous
  for _, button in ipairs(tabButtons) do
    button:SetLabel(L[button.labelKey])
    button:SetActive(button.id == state.tab)
    button:ClearAllPoints()
    if previous then button:SetPoint("LEFT", previous, "RIGHT", GAP, 0)
    else button:SetPoint("TOPLEFT", panel, "TOPLEFT", PADDING_X, -TABS_TOP) end
    previous = button
  end
  local windowEnd = InstanceRuns.WindowEnd(records, index)
  local loot = InstanceRuns.Loot(state.characterKey, record, windowEnd)
  local height
  if state.tab == TAB_OVERVIEW then
    fillTimeline(record, records, index)
    height = fillAwards(record, loot)
  elseif state.tab == TAB_LOOT then
    height = fillLoot(loot)
  elseif state.tab == TAB_GROUP then
    height = fillGroup(record)
  else
    height = fillEnemies(record, records, index)
  end
  showPage(state.tab, height)
end

-- Fenster öffnen: characterKey (Standard: eingeloggter Charakter), recordTime = Lauf (time des Eintrags; Standard: der
-- offene Lauf, sonst der jüngste abgeschlossene). false, wenn es keinen solchen Lauf gibt.
function DungeonRecapWindow.Show(characterKey, recordTime)
  if not ns.db then return false end
  state.characterKey = characterKey or ns.characterKey
  local records = ns.History.GetInstanceLog(state.characterKey)
  local record
  if recordTime then
    record = findRecord(records, recordTime)
  elseif records[1] and records[1].isCurrent then
    record = records[1]
  else
    record = latestCompleted(records)
  end
  ns.Debug("recap", "dungeon recap show: requested %s, current %s, found %s", recordTime,
    records[1] and records[1].isCurrent and true or false, record and record.time)
  if not record then return false end
  state.time, state.tab = record.time, TAB_OVERVIEW
  refresh()
  body:ScrollTo(0)
  panel:Show()
  return true
end

function DungeonRecapWindow.IsShown()
  return panel:IsShown()
end

-- Test-Zugriff
function DungeonRecapWindow.Parts()
  return { tiles = tiles, awardRows = awardRows, playerRows = playerRows, mobRows = mobRows, bossRows = bossRows,
    lootRows = lootList.rows, header = header, info = infoText, delta = deltaText, duration = durationText,
    portrait = bossPortrait, timeline = timeline, lootList = lootList, runsButton = runsButton, pages = pages,
    tabs = tabButtons, state = state }
end

function DungeonRecapWindow.SetTab(id)
  state.tab = id
  refresh()
end

local sinceUpdate = 0
ns.SetUpdateScript(panel, "DungeonRecapWindow", function(_, elapsed)
  sinceUpdate = sinceUpdate + elapsed
  if sinceUpdate < UPDATE_INTERVAL then return end
  sinceUpdate = 0
  refresh()
end)

ns.RegisterApply(function()
  if panel:IsShown() then refresh() end
end)

-- Nach dem Endboss und dem Einsammeln der Messerzahlen (RunMeter.lua) von selbst öffnen
ns.RunMeter.OnReady(function(run)
  if ns.db.dungeonRecapAutoOpen then DungeonRecapWindow.Show(ns.characterKey, run.startedAt) end
end)
