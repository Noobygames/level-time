-- Fenster "Dungeon- und Raid-Runs" (Roadmap 493; /lt runs, Knopf und Zeilenklick in Verlauf > Instanzen), V2 nach
-- docs/clickdummy/project/DungeonRunV2.dc.html (LT-797). Links die Läufe eines Charakters (neueste zuerst, nach Datum
-- gruppiert, Filter Alle/Dungeons/Raids, Zeile 32 mit Marke ›/★/!/R, Name und Zeit), rechts der gewählte Lauf:
-- Heldenband (Porträt des Endbosses, im laufenden Lauf des nächsten Bosses; Name, Datum, Level, Status, Gruppe | Zeit und
-- Abstand), Werte-Zeile (Bosse, Tode, Kills, XP/h, Geld, Quests), Zeitachse mit zwei Spuren (dieser Lauf gegen Bestzeit oder
-- letzten Lauf, ein nummerierter Marker je Boss; der Vergleichsschalter sitzt an der Zeitachse), darunter die Reiter Bosse
-- (Nummer, Porträt, Split, Abstand mit Balken, XP, Beute-Symbole mit Item-Tooltip; Vergleichszeit im Zeilen-Tooltip) und Beute
-- (Gegenstand mit Qualitätsrahmen, Wurf, Ergebnis); der Primärknopf "Recap" steht unten rechts. Im laufenden Lauf steht beim
-- nächsten Boss "läuft". Zeitabstände über Lib/RunDelta.lua (blau ▲ schneller, orange ▼ langsamer), grün/rot nur Status.
-- Im Fensterkopf nur der Dungeon Guide (nur mit Guide-Daten). Daten aus History.GetInstanceLog und InstanceRuns.lua.
-- Läuft der gewählte Lauf noch, rechnet das Fenster einmal je Sekunde neu.
-- Maße nach docs/clickdummy/DESIGN.md (1000x680, Kopf 40, Controls 28, Abstände 4/8/12/16/24); Zahlenzellen brechen nie um.
-- shortcut: die Liste zeigt die neuesten MAX_LIST_ROWS Läufe des Filters; bei Bedarf Lazy Load wie in TableView.
local _, ns = ...
local L = ns.L
local Widgets = ns.Widgets
local Theme = ns.Theme
if ns.CORE_MISSING then return end  -- veraltete Basis (Core/Bootstrap.lua)
local Format = ns.Format
local InstanceBosses = ns.InstanceBosses
local InstanceRuns = ns.InstanceRuns
local CreatureModel = ns.CreatureModel
local RunDelta = ns.RunDelta

local InstanceRunWindow = {}
ns.InstanceRunWindow = InstanceRunWindow

-- Maße nach docs/clickdummy/DESIGN.md (Abstände 4/8/12/16/24, Kopf 40, Listenzeile 32, Fenster groß 1000x680)
local WIDTH, HEIGHT = 1000, 680
local PAD_X, PAD_Y = Widgets.WINDOW_PAD_X, Widgets.WINDOW_PAD_Y
local GAP = Widgets.GROUP_GAP
local TITLE_HEIGHT = Widgets.HEADER_HEIGHT
local LIST_WIDTH = 280
local FILTER_HEIGHT = Widgets.ROW_COMPACT
local ROW_HEIGHT = Widgets.ROW_LIST
local MAX_LIST_ROWS = 100
local TABS_TOP = TITLE_HEIGHT + GAP
local CONTENT_TOP = TABS_TOP + FILTER_HEIGHT + GAP
local DETAIL_LEFT = PAD_X + LIST_WIDTH + PAD_X
local DETAIL_WIDTH = WIDTH - DETAIL_LEFT - PAD_X
local FOOTER_HEIGHT = FILTER_HEIGHT + GAP  -- Primärknopf unten rechts
local HERO_PORTRAIT_SIZE = 48
local FACT_COUNT = 6
local FACT_HEIGHT = 56
local FACT_PADDING = Widgets.GROUP_GAP
local TRACK_BAR_HEIGHT = 6
local TABLE_ROW_HEIGHT = Widgets.ROW_COMPACT  -- Kopfzeile
local BOSS_ROW_HEIGHT = Widgets.ROW_LIST
local ROW_PORTRAIT_SIZE = 24
local NUMBER_WIDTH = 24  -- Spalte "#" links
local LOOT_ICON_SIZE = 16
local DIFF_BAR_WIDTH = 64  -- Abstand als Balken: links blau = schneller, rechts orange = langsamer
local COLUMN_GAP = Widgets.GROUP_GAP  -- zwischen den Zahlenspalten
local SECTION_GAP = Widgets.SECTION_GAP
local LINE_GAP = Widgets.LINE_GAP
local SCROLL_STEP = 40
local UPDATE_INTERVAL = 1
local SECONDS_PER_HOUR = 3600
local BORDER = 1

local ALL = "all"
local FILTERS = {
  { id = ALL, label = "DUNGEON_RUNS_FILTER_ALL" },
  { id = InstanceRuns.DUNGEON, label = "DUNGEON_RUNS_FILTER_DUNGEONS" },
  { id = InstanceRuns.RAID, label = "DUNGEON_RUNS_FILTER_RAIDS" },
}
local COMPARES = {
  { id = InstanceRuns.BEST, label = "DUNGEON_RUNS_COMPARE_BEST", column = "DUNGEON_RUNS_COLUMN_BEST" },
  { id = InstanceRuns.LAST, label = "DUNGEON_RUNS_COMPARE_LAST", column = "DUNGEON_RUNS_COLUMN_LAST" },
}
local TAB_BOSSES, TAB_LOOT = "bosses", "loot"
local TABS = {
  { id = TAB_BOSSES, label = "DUNGEON_RUNS_TILE_BOSSES" },
  { id = TAB_LOOT, label = "DUNGEON_RUNS_LOOT" },
}

local state = { characterKey = nil, filter = ALL, compare = InstanceRuns.BEST, selected = nil, tab = TAB_BOSSES }

local function colored(colorName, text)
  return Theme.Hex(colorName) .. text .. "|r"
end

-- Farbige 1-px-Linie (Trenner, Rahmen) im Elternteil
local function newLine(parent, colorName)
  local line = parent:CreateTexture(nil, "ARTWORK")
  line:SetColorTexture(Theme.RGB(colorName or "divider"))
  return line
end

---------------------------------------------------------------------------
-- Rahmen
---------------------------------------------------------------------------
local panelName = ns.GlobalName("DungeonRuns")
local panel = Widgets.CreatePanel(panelName, 0.95)
panel:SetSize(WIDTH, HEIGHT)
panel:SetPoint("CENTER", 0, 40)
panel:SetFrameStrata("DIALOG")
panel:SetScript("OnDragStart", panel.StartMoving)
panel:SetScript("OnDragStop", panel.StopMovingOrSizing)
panel:Hide()
table.insert(UISpecialFrames, panelName)  -- mit ESC schließen

local windowHeader = Widgets.CreateWindowHeader(panel, "")
windowHeader:SetIcon("Interface\\Icons\\INV_Helmet_08")  -- Dungeon
local title = windowHeader
-- Dungeon Guide von Hand öffnen (Assist/DungeonGuide.lua, nur mit Guide-Daten)
local guideButton = Widgets.CreateButton(windowHeader.actions, 1, FILTER_HEIGHT, function() ns.DungeonGuide.Open() end)
guideButton:SetPoint("RIGHT")
Widgets.AttachTooltip(guideButton, function() return L.DUNGEON_GUIDE_SHOW end, function() return L.DUNGEON_GUIDE_SHOW_TIP end)
ns.RegisterApply(function()
  guideButton:SetText(L.DUNGEON_GUIDE_BUTTON)
  guideButton:SetWidth(math.ceil(guideButton.label:GetStringWidth()) + Widgets.BUTTON_TEXT_PADDING)
  guideButton:SetShown(ns.DungeonGuide.IsAvailable())
end)

local refresh

-- Reiterzeile (Filter, Vergleich oder Bosse/Beute): options = { { id, label } }, onPick(id)
local function createToggles(parent, options, onPick)
  local tabs = {}
  for index, option in ipairs(options) do
    tabs[index] = Widgets.CreateTab(parent, "GameFontNormalSmall", function() onPick(option.id) end)
    tabs[index].id, tabs[index].labelKey = option.id, option.label
  end
  return tabs
end

-- Reiter nebeneinander; der erste hängt mit (point, anchor, relativePoint, x, y) am Ankerpunkt, spacing = Abstand dazwischen
local function layoutToggles(tabs, active, point, anchor, relativePoint, x, y, spacing)
  for index, tab in ipairs(tabs) do
    local count = rawget(tab, "countText")  -- Zahl hinter dem Reiternamen (rawget: unbekannte Felder liefern im Test eine Funktion)
    tab:SetLabel(count and (L[tab.labelKey] .. " " .. count) or L[tab.labelKey])
    tab:SetHeight(FILTER_HEIGHT)
    tab:SetActive(tab.id == active)
    tab:ClearAllPoints()
    if index == 1 then
      tab:SetPoint(point, anchor, relativePoint, x, y)
    else
      tab:SetPoint("LEFT", tabs[index - 1], "RIGHT", spacing or LINE_GAP, 0)
    end
  end
end

local filterTabs = createToggles(panel, FILTERS, function(id)
  state.filter, state.selected = id, nil
  refresh()
end)

---------------------------------------------------------------------------
-- Liste der Läufe: nach Datum gruppiert, Zeile 32 (Marke, Name, Zeit)
---------------------------------------------------------------------------
local listArea = Widgets.CreateScrollArea(panel, { step = SCROLL_STEP, keepInRange = true })
listArea:SetPoint("TOPLEFT", PAD_X, -CONTENT_TOP)
listArea:SetPoint("BOTTOMLEFT", PAD_X, PAD_Y)
listArea:SetWidth(LIST_WIDTH)
local listContent = CreateFrame("Frame", nil, listArea)
listContent:SetSize(LIST_WIDTH, 1)
listArea:SetScrollChild(listContent)
local listRows, dayHeads = {}, {}
local MARK_WIDTH = 16
local DAY_HEAD_HEIGHT = Widgets.ROW_COMPACT

local function createListRow()
  local row = Widgets.CreateListRow(listContent, ROW_HEIGHT)  -- mit Hover- und Auswahlgrund
  row:SetWidth(LIST_WIDTH)
  row.badge = row:CreateFontString(nil, "OVERLAY", Theme.Font("title"))  -- Marke ›/★/!/R in eigener Spalte
  row.badge:SetPoint("LEFT", GAP, 0)
  row.badge:SetWidth(MARK_WIDTH)
  row.time = row:CreateFontString(nil, "OVERLAY", Theme.Font("body"))
  row.time:SetPoint("RIGHT", -GAP, 0)
  row.time:SetTextColor(unpack(Theme.COLORS.textSecondary))
  row.name = row.text
  row.name:ClearAllPoints()
  row.name:SetPoint("LEFT", GAP + MARK_WIDTH + GAP, 0)
  row.name:SetPoint("RIGHT", row.time, "LEFT", -GAP, 0)
  row.name:SetWordWrap(false)
  Widgets.AttachTooltip(row, function() return row.tipTitle end, function() return row.tipText end)
  row:SetScript("OnClick", function(self)
    state.selected = self.recordTime
    refresh()
  end)
  return row
end

-- Marke eines Laufs in der Liste: laufend ›, Bestzeit ★, nicht beendet !, Raid R; dazu der Text für den Tooltip
local function markOf(records, index)
  local record = records[index]
  if record.isCurrent then return colored("accent", "›"), L.DUNGEON_RUNS_STATUS_RUNNING end
  if InstanceRuns.IsBest(records, index) then return colored("accent", "★"), L.DUNGEON_RUNS_BADGE_BEST end
  if InstanceBosses.List(record.mapID, record.difficultyID) and not InstanceRuns.IsCompleted(record) then
    return colored("bad", "!"), L.DUNGEON_RUNS_BADGE_OPEN
  end
  if record.instanceType == InstanceRuns.RAID then return colored("muted", "R"), L.DUNGEON_RUNS_BADGE_RAID end
  return "", nil
end

local function matchesFilter(record)
  return state.filter == ALL or record.instanceType == state.filter
end

-- Indizes der sichtbaren Läufe (neueste zuerst, höchstens MAX_LIST_ROWS)
local function visibleIndices(records)
  local indices = {}
  for index, record in ipairs(records) do
    if matchesFilter(record) then indices[#indices + 1] = index end
    if #indices >= MAX_LIST_ROWS then break end
  end
  return indices
end

local function renderList(records, indices, selectedIndex)
  local y, day, heads = 0, nil, 0
  for position, index in ipairs(indices) do
    local record = records[index]
    local recordDay = date(L.FULL_DATE_FORMAT, record.time)
    if recordDay ~= day then  -- Datumskopf je Tag
      day, heads = recordDay, heads + 1
      local head = dayHeads[heads]
      if not head then
        head = listContent:CreateFontString(nil, "OVERLAY", Theme.Font("label"))
        head:SetTextColor(Theme.RGB("labelText"))
        dayHeads[heads] = head
      end
      head:ClearAllPoints()
      head:SetPoint("TOPLEFT", GAP, -y - GAP)
      head:SetText(recordDay)
      head:Show()
      y = y + DAY_HEAD_HEIGHT
    end
    local row = listRows[position]
    if not row then
      row = createListRow()
      listRows[position] = row
    end
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", 0, -y)
    row.recordTime = record.time
    row.name:SetText(record.name or "?")
    local mark, markTip = markOf(records, index)
    row.badge:SetText(mark)
    row.time:SetText(Format.Duration(InstanceRuns.Seconds(record)))
    row.tipTitle = record.name or "?"
    row.tipText = date(L.DATE_FORMAT, record.time) .. (markTip and (" · " .. markTip) or "")
    row:SetSelected(index == selectedIndex)
    row:Show()
    y = y + ROW_HEIGHT
  end
  for position = #indices + 1, #listRows do listRows[position]:Hide() end
  for position = heads + 1, #dayHeads do dayHeads[position]:Hide() end
  listContent:SetHeight(math.max(1, y))
end

---------------------------------------------------------------------------
-- Details des gewählten Laufs (eigener Bildlauf: Raids haben viele Bosse)
---------------------------------------------------------------------------
local detailArea = Widgets.CreateScrollArea(panel, { step = SCROLL_STEP, keepInRange = true })
detailArea:SetPoint("TOPLEFT", DETAIL_LEFT, -CONTENT_TOP)
detailArea:SetPoint("BOTTOMRIGHT", -PAD_X, PAD_Y + FOOTER_HEIGHT)
local detail = CreateFrame("Frame", nil, detailArea)
detail:SetSize(DETAIL_WIDTH, 1)
detailArea:SetScrollChild(detail)
local emptyText = detail:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
emptyText:SetPoint("TOPLEFT")

local function newText(parent, role, justify, colorName)
  local text = parent:CreateFontString(nil, "OVERLAY", Theme.Font(role or "body"))
  text:SetJustifyH(justify or "LEFT")
  text:SetWordWrap(false)
  if colorName then text:SetTextColor(Theme.RGB(colorName)) end
  return text
end

-- Heldenband: Porträt, Name und Meta | Zeit und Abstand
local endBossPortrait = CreatureModel.Create(detail, HERO_PORTRAIT_SIZE)
endBossPortrait:SetPoint("TOPLEFT")
CreatureModel.AddBorder(endBossPortrait)
local runTime = newText(detail, "huge", "RIGHT", "text")
runTime:SetPoint("TOPRIGHT")
local runDelta = newText(detail, "title", "RIGHT")
runDelta:SetPoint("TOPRIGHT", runTime, "BOTTOMRIGHT", 0, -LINE_GAP)
local runName = newText(detail, "title", "LEFT", "accent")
runName:SetPoint("TOPLEFT", endBossPortrait, "TOPRIGHT", GAP + LINE_GAP, 0)
local runInfo = newText(detail, "body", "LEFT", "textSecondary")
runInfo:SetPoint("TOPLEFT", runName, "BOTTOMLEFT", 0, -LINE_GAP)
local HERO_HEIGHT = HERO_PORTRAIT_SIZE

-- Primärknopf "Recap" unten rechts: Dungeon-Recap des gewählten Laufs (abgeschlossen oder der laufende)
local recapButton = Widgets.CreateButton(panel, 60, FILTER_HEIGHT, function()
  ns.DungeonRecapWindow.Show(state.characterKey, state.selected)
end)
recapButton:SetPrimary(true)
recapButton:SetPoint("BOTTOMRIGHT", -PAD_X, PAD_Y)
Widgets.AttachTooltip(recapButton, function() return L.DUNGEON_RECAP_BUTTON end, function() return L.DUNGEON_RECAP_BUTTON_TIP end)

-- Werte-Zeile: sechs Kernwerte, Beschriftung über dem Wert, Trenner 1 px
local factTop, factBottom = newLine(detail), newLine(detail)
local FACT_WIDTH = DETAIL_WIDTH / FACT_COUNT
local tiles = {}
for index = 1, FACT_COUNT do
  local tile = CreateFrame("Frame", nil, detail)
  tile:SetSize(FACT_WIDTH, FACT_HEIGHT)
  tile:EnableMouse(true)
  tile.label = newText(tile, "label", "LEFT", "labelText")
  tile.label:SetPoint("TOPLEFT", FACT_PADDING + LINE_GAP, -FACT_PADDING)
  tile.label:SetPoint("RIGHT", -FACT_PADDING, 0)
  tile.value = newText(tile, "body", "LEFT", "text")
  tile.value:SetPoint("TOPLEFT", tile.label, "BOTTOMLEFT", 0, -LINE_GAP)
  tile.value:SetPoint("RIGHT", -FACT_PADDING, 0)
  if index > 1 then
    tile.separator = newLine(tile)
    tile.separator:SetPoint("TOPLEFT")
    tile.separator:SetPoint("BOTTOMLEFT")
    tile.separator:SetWidth(BORDER)
  end
  Widgets.AttachTooltip(tile, function() return tile.tipTitle end, function() return tile.tipText end)
  tiles[index] = tile
end

-- Zeitachse: Kopf (Titel, Vergleichsschalter) und zwei Spuren (dieser Lauf, Vergleich) mit Markern je Boss
local axisTitle = newText(detail, "title", "LEFT", "accent")
local compareLabel = newText(detail, "label", "RIGHT", "labelText")
local compareTabs = createToggles(detail, COMPARES, function(id)
  state.compare = id
  refresh()
end)
local timeline = ns.RunTimeline.Create(detail, DETAIL_WIDTH)

-- Reiter Bosse / Beute (Unterstrich), Trenner darunter
local contentTabs = createToggles(detail, TABS, function(id)
  state.tab = id
  refresh()
end)
local tabsLine = newLine(detail)

-- Bosstabelle: Nummer, (Porträt,) Name links, Zahlenspalten rechts (Split, Abstand, Balken, XP; Breite nach Inhalt,
-- layoutColumns); portraitSize nil = Kopfzeile ohne Porträt
local NUMBER_COLUMNS = 3
local function createTableRow(fontObject, portraitSize)
  local row = CreateFrame("Frame", nil, detail)
  row:SetSize(DETAIL_WIDTH, portraitSize and BOSS_ROW_HEIGHT or TABLE_ROW_HEIGHT)
  row.cells = {}
  for column = NUMBER_COLUMNS, 1, -1 do
    local cell = row:CreateFontString(nil, "OVERLAY", fontObject)
    cell:SetJustifyH("RIGHT")
    cell:SetWordWrap(false)  -- "nicht getötet" bleibt einzeilig statt die nächste Zeile zu überlappen
    row.cells[column + 1] = cell
  end
  row.number = row:CreateFontString(nil, "OVERLAY", fontObject)
  row.number:SetPoint("LEFT", GAP, 0)
  row.number:SetWidth(NUMBER_WIDTH)
  row.number:SetJustifyH("RIGHT")
  local nameLeft = GAP + NUMBER_WIDTH + GAP
  if portraitSize then
    row.portrait = CreatureModel.Create(row, portraitSize)
    row.portrait:SetPoint("LEFT", nameLeft, 0)
    nameLeft = nameLeft + portraitSize + GAP
  end
  local name = row:CreateFontString(nil, "OVERLAY", fontObject)
  name:SetPoint("LEFT", nameLeft, 0)
  name:SetPoint("RIGHT", row.cells[2], "LEFT", -GAP, 0)
  name:SetJustifyH("LEFT")
  name:SetWordWrap(false)
  row.cells[1] = name
  if portraitSize then  -- Abstandsbalken: Mittellinie, Füllung nach links (schneller) oder rechts (langsamer)
    row.barBack = row:CreateTexture(nil, "ARTWORK")
    row.barBack:SetColorTexture(Theme.RGB("surface"))
    row.barBack:SetSize(DIFF_BAR_WIDTH, TRACK_BAR_HEIGHT)
    row.barFill = row:CreateTexture(nil, "ARTWORK", nil, 1)
    row.barFill:SetHeight(TRACK_BAR_HEIGHT)
    row.barMid = row:CreateTexture(nil, "ARTWORK", nil, 2)
    row.barMid:SetColorTexture(Theme.RGB("border"))
    row.barMid:SetSize(BORDER, BOSS_ROW_HEIGHT / 2)
  end
  return row
end

-- Zahlenspalten (Zellen 2 bis 4) der Zeilen nach dem breitesten Text je Spalte; leere Spalte = Breite 0 (ausgeblendet).
-- Zwischen Abstand (Zelle 3) und Split (Zelle 2) sitzt der Balken (nur Bosszeilen)
local function layoutColumns(rows)
  local right = 0
  for column = NUMBER_COLUMNS + 1, 2, -1 do
    local cells = {}
    for _, row in ipairs(rows) do cells[#cells + 1] = row.cells[column] end
    -- Erst alle zeigen: WidestText misst nur sichtbare Zellen, sonst bliebe eine einmal leere Spalte für immer weg
    for _, cell in ipairs(cells) do cell:Show() end
    local width = Widgets.WidestText(cells)
    for index, cell in ipairs(cells) do
      cell:SetShown(width > 0)
      cell:SetWidth(width)
      cell:ClearAllPoints()
      cell:SetPoint("RIGHT", rows[index], "RIGHT", -right, 0)
    end
    if width > 0 then right = right + width + COLUMN_GAP end
    if column == 3 then  -- Balken links neben dem Abstand
      for _, row in ipairs(rows) do
        if rawget(row, "barBack") then  -- rawget: Kopfzeile ohne Balken (im Test liefern unbekannte Felder eine Funktion)
          row.barBack:ClearAllPoints()
          row.barBack:SetPoint("RIGHT", row, "RIGHT", -right, 0)
          row.barMid:ClearAllPoints()
          row.barMid:SetPoint("CENTER", row.barBack, "CENTER")
        end
      end
      right = right + DIFF_BAR_WIDTH + COLUMN_GAP
    end
  end
end

local tableHeader = createTableRow(Theme.Font("label"))
for _, cell in ipairs(tableHeader.cells) do cell:SetTextColor(Theme.RGB("accent")) end  -- Spaltenköpfe in Gold
tableHeader.number:SetTextColor(Theme.RGB("accent"))
local bossRows = {}

-- Reiter Beute: Zeilen mit Gegenstand (Symbol mit Qualitätsrahmen, Link), Wurf und Ergebnis (UI/RunLootList.lua)
local lootList = ns.RunLootList.Create(detail, DETAIL_WIDTH)

local function deltaText(value, reference)
  if not (value and reference) then return "" end
  return RunDelta.Text(value - reference)
end

local function setTile(index, label, value, tipText)
  local tile = tiles[index]
  tile.label:SetText(L[label])
  tile.value:SetText(value)
  tile.tipTitle, tile.tipText = L[label], tipText
end

local function fillTiles(record)
  local counters = record.counters
  local rate = (record.seconds or 0) > 0 and (record.xp or 0) * SECONDS_PER_HOUR / record.seconds or 0
  local rares = InstanceBosses.RaresKilled(record)
  local progress = InstanceBosses.ProgressText(record) or "-"
  setTile(1, "DUNGEON_RUNS_TILE_BOSSES",
    rares > 0 and (progress .. " " .. colored("accent", string.format(L.DUNGEON_RUNS_RARES, rares))) or progress)
  local deaths = counters.deaths or 0
  setTile(2, "DUNGEON_RUNS_TILE_DEATHS", deaths > 0 and colored("bad", tostring(deaths)) or "0")
  setTile(3, "DUNGEON_RUNS_TILE_KILLS", tostring(counters.kills or 0))
  setTile(4, "DUNGEON_RUNS_TILE_XP",
    (record.xp or 0) > 0 and string.format(L.DUNGEON_RUNS_XP_PER_HOUR, Format.Number(rate)) or "-")
  setTile(5, "DUNGEON_RUNS_TILE_MONEY", counters.money and Format.Money(counters.money) or "-")
  setTile(6, "DUNGEON_RUNS_TILE_QUESTS", counters.quests and tostring(counters.quests) or "-")
end

-- Bosse in Dungeon-Reihenfolge, danach besiegte Bosse außerhalb der Bossliste in Kill-Reihenfolge
local function bossOrder(record)
  local order, listed = {}, {}
  for _, id in ipairs(InstanceBosses.RunList(record) or {}) do
    order[#order + 1], listed[id] = id, true
  end
  for id in string.gmatch(record.bosses or "", "%d+") do
    id = tonumber(id)
    if not listed[id] then order[#order + 1], listed[id] = id, true end
  end
  return order
end

-- Erster lebender Boss der Reihenfolge ohne Rare (nächster Boss des laufenden Laufs), nil ohne
local function nextBossOf(record, order)
  local killed = InstanceBosses.Killed(record)
  for _, id in ipairs(order) do
    if not killed[id] and not InstanceBosses.IsRare(id) then return id end
  end
end

-- { [NPC-ID] = Sekunden } der Rare eines Laufs (Vergleichsspalte)
local function rareSplits(record)
  local splits = {}
  for _, rare in ipairs(record and InstanceBosses.Rares(record) or {}) do splits[rare.npcID] = rare.seconds end
  return splits
end

-- Tooltip einer Bosszeile: Name, Vergleichszeit (row.referenceText) und bekannte Beute ab rar (Assist/BossLoot.lua);
-- ohne beides kein Tooltip
local function showBossTooltip(row)
  if not (row.npcID or row.encounterID or row.referenceText) then return end
  GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
  -- Vergleichszeit hinter dem Namen: eine Zeile, die Beute-Zeilen darunter bleiben an ihrem Platz
  GameTooltip:AddLine((row.cells[1]:GetText() or "") .. (row.referenceText and ("  " .. colored("muted", row.referenceText)) or ""))
  local function reload()
    if GameTooltip:IsOwned(row) then showBossTooltip(row) end
  end
  local hasLoot = (row.npcID or row.encounterID)
    and ns.BossLoot.AddLines(GameTooltip, ns.BossLoot.ForBoss(row.npcID, row.mapID, row.encounterID), reload)
  if hasLoot or row.referenceText then
    GameTooltip:Show()
  else
    GameTooltip:Hide()
  end
end

-- Zeile der Bosstabelle (wiederverwendet) an Position index
local function bossRow(index)
  local row = bossRows[index]
  if not row then
    row = createTableRow(Theme.Font("body"), ROW_PORTRAIT_SIZE)
    row:EnableMouse(true)
    row:SetScript("OnEnter", showBossTooltip)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- Beute-Symbole rechts im Namensfeld, jedes mit Item-Tooltip; danach wieder der Tooltip der Zeile
    row.loot = row:CreateFontString(nil, "OVERLAY", Theme.Font("body"))
    row.loot:SetPoint("RIGHT", row.barBack, "LEFT", -GAP, 0)
    row.cells[1]:SetPoint("RIGHT", row.loot, "LEFT", -GAP, 0)
    Widgets.EnableItemLinks(row, function(self)
      if self:IsMouseOver() then showBossTooltip(self) else GameTooltip:Hide() end
    end)
  end
  bossRows[index] = row
  row:Show()
  return row
end

-- NPC einer Bosszeile: Porträt und Beute-Symbole (nil ohne Beute); mapID/encounterID für die Journal-Beute (Retail)
local function setRowNpc(row, npcID, mapID, encounterID)
  row.npcID, row.mapID, row.encounterID = npcID, mapID, encounterID
  CreatureModel.Set(row.portrait, npcID)
  row.loot:SetText(ns.BossLoot.IconLinks(ns.BossLoot.ForBoss(npcID, mapID, encounterID), LOOT_ICON_SIZE) or "")
end

-- Abstand als Balken: nach links (schneller, info) oder rechts (langsamer, warning), Länge nach dem größten Abstand
local function setDiffBar(row, difference, maxAbs)
  local shown = difference ~= nil
  row.barBack:SetShown(shown)
  row.barMid:SetShown(shown)
  row.barFill:SetShown(shown and difference ~= 0)
  if not shown or difference == 0 then return end
  local half = DIFF_BAR_WIDTH / 2
  row.barFill:ClearAllPoints()
  row.barFill:SetPoint(difference < 0 and "RIGHT" or "LEFT", row.barBack, "CENTER")
  row.barFill:SetWidth(math.max(1, half * math.abs(difference) / maxAbs))
  row.barFill:SetColorTexture(Theme.RGB(RunDelta.ColorName(difference)))
end

-- Zeitenzeile "Bestzeit: 12:34" für den Tooltip einer Bosszeile (false ohne Vergleichszeit, nie nil: Rahmenfelder)
local function referenceText(compare, referenceSplit)
  if not referenceSplit then return false end
  return L[compare.column] .. ": " .. Format.Duration(referenceSplit)
end

-- Status eines nicht besiegten Bosses: im laufenden Lauf "läuft" beim nächsten und "-" bei den übrigen (kein "nicht
-- getötet", das wirkt dort wie ein Fehlschlag), sonst "nicht getötet"
local function pendingText(record, id, nextID)
  if not record.isCurrent then return colored("muted", L.DUNGEON_RUNS_NOT_KILLED) end
  if id == nextID then return colored("accent", L.DUNGEON_RUNS_STATUS_RUNNING) end
  return colored("muted", "-")
end

-- Bosstabelle füllen ab y; Rückgabe: neues y. nextID = nächster Boss des Laufs (nil ohne)
local function fillBosses(record, reference, compare, xpById, order, nextID, y)
  local cells = tableHeader.cells
  local showXp = next(xpById) ~= nil  -- Höchststufe und Raids ohne XP: Spalte weglassen
  tableHeader.number:SetText("#")
  cells[1]:SetText(L.DUNGEON_RUNS_COLUMN_BOSS)
  cells[2]:SetText(L.DUNGEON_RUNS_COLUMN_SPLIT)
  cells[3]:SetText(L.DUNGEON_RUNS_COLUMN_DIFF)
  cells[4]:SetText(showXp and L.DUNGEON_RUNS_COLUMN_XP or "")
  tableHeader:ClearAllPoints()
  tableHeader:SetPoint("TOPLEFT", detail, "TOPLEFT", 0, -y)
  tableHeader:Show()
  local killed, splits = InstanceBosses.Killed(record), InstanceRuns.Splits(record)
  local referenceSplits = reference and InstanceRuns.Splits(reference) or {}
  local maxAbs = 1
  for _, id in ipairs(order) do
    if splits[id] and referenceSplits[id] then maxAbs = math.max(maxAbs, math.abs(splits[id] - referenceSplits[id])) end
  end
  local activeRows = { tableHeader }
  for index, id in ipairs(order) do
    local row = bossRow(index)
    activeRows[#activeRows + 1] = row
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", tableHeader, "BOTTOMLEFT", 0, -(index - 1) * BOSS_ROW_HEIGHT)
    setRowNpc(row, InstanceBosses.NpcID(id), record.mapID, id)
    row.number:SetText(tostring(index))
    row.number:SetTextColor(Theme.RGB("note"))
    local name = InstanceBosses.Name(id) or tostring(id)
    if InstanceBosses.IsRare(id) then name = name .. colored("accent", " " .. L.DUNGEON_RUNS_RARE_TAG) end
    local split, referenceSplit = splits[id], referenceSplits[id]
    row.cells[1]:SetText(killed[id] and name or colored(id == nextID and record.isCurrent and "accent" or "muted", name))
    row.cells[2]:SetText(killed[id] and (split and Format.Duration(split) or "?") or pendingText(record, id, nextID))
    row.cells[3]:SetText(deltaText(split, referenceSplit))
    row.cells[4]:SetText(xpById[id] and Format.Number(xpById[id]) or "")
    row.cells[4]:SetTextColor(Theme.RGB("textSecondary"))
    row.referenceText = referenceText(compare, referenceSplit)
    setDiffBar(row, split and referenceSplit and (split - referenceSplit) or nil, maxAbs)
  end
  -- Rare ohne Encounter (nur besiegte, nie Fortschritt) unter den Bossen
  local rows, referenceRares = #order, rareSplits(reference)
  for _, rare in ipairs(InstanceBosses.Rares(record)) do
    rows = rows + 1
    local row, referenceSplit = bossRow(rows), referenceRares[rare.npcID]
    activeRows[#activeRows + 1] = row
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", tableHeader, "BOTTOMLEFT", 0, -(rows - 1) * BOSS_ROW_HEIGHT)
    setRowNpc(row, rare.npcID)
    row.number:SetText(tostring(rows))
    row.number:SetTextColor(Theme.RGB("note"))
    row.cells[1]:SetText((rare.name or tostring(rare.npcID)) .. colored("accent", " " .. L.DUNGEON_RUNS_RARE_TAG))
    row.cells[2]:SetText(Format.Duration(rare.seconds))
    row.cells[3]:SetText(deltaText(rare.seconds, referenceSplit))
    row.cells[4]:SetText("")
    row.referenceText = referenceText(compare, referenceSplit)
    setDiffBar(row, referenceSplit and (rare.seconds - referenceSplit) or nil, maxAbs)
  end
  for index = rows + 1, #bossRows do bossRows[index]:Hide() end
  layoutColumns(activeRows)
  return y + TABLE_ROW_HEIGHT + rows * BOSS_ROW_HEIGHT
end

-- Bosse des Laufs in Anzeigereihenfolge (Nummern der Zeitachse; auch für den Dungeon-Recap)
InstanceRunWindow.BossOrder = bossOrder

local function statusText(record)
  if record.isCurrent then return colored("accent", L.DUNGEON_RUNS_STATUS_RUNNING) end
  if InstanceRuns.IsCompleted(record) then return colored("good", L.DUNGEON_RUNS_STATUS_DONE) end
  local progress = InstanceBosses.ProgressText(record)
  if not progress then return "" end
  return colored("bad", string.format(L.DUNGEON_RUNS_STATUS_OPEN, progress))
end

-- Abstand des Laufs zum Vergleich: abgeschlossen = Gesamtzeit, läuft = beim letzten Boss mit Vergleichszeit, nicht
-- beendet = keiner (nil)
local function heroDifference(record, reference)
  if not reference then return nil end
  if InstanceRuns.IsCompleted(record) then
    return InstanceRuns.Seconds(record) - InstanceRuns.Seconds(reference)
  elseif record.isCurrent then
    local referenceSplits, lastSplit, difference = InstanceRuns.Splits(reference), nil, nil
    for id, split in pairs(InstanceRuns.Splits(record)) do
      if referenceSplits[id] and (not lastSplit or split > lastSplit) then
        lastSplit, difference = split, split - referenceSplits[id]
      end
    end
    return difference
  end
end

-- Heldenband füllen: Porträt (laufend: nächster Boss, sonst Endboss), Name, Meta, Zeit und Abstand
local function fillHero(record, reference, compare, order)
  runName:SetText(record.name or "?")
  local portraitID = InstanceBosses.EndBoss(InstanceBosses.RunList(record))
  local nextID = nextBossOf(record, order)
  if record.isCurrent and not InstanceRuns.IsCompleted(record) and nextID then portraitID = nextID end
  CreatureModel.Set(endBossPortrait, InstanceBosses.NpcID(portraitID))
  local info = string.format(L.DUNGEON_RUNS_INFO, date(L.DATE_FORMAT, record.time), record.level or "?", statusText(record))
  if record.groupSize then info = info .. " · " .. L.DUNGEON_RUNS_TILE_GROUP .. " " .. record.groupSize end
  runInfo:SetText(info)
  runTime:SetText(Format.Duration(InstanceRuns.Seconds(record)))
  local difference = heroDifference(record, reference)
  runDelta:SetText(difference and string.format(L[compare.id == InstanceRuns.BEST and "DUNGEON_RUN_VS_BEST"
    or "DUNGEON_RUN_VS_LAST"], RunDelta.Text(difference)) or "")
end

-- Zeitachse ab y: Kopf (Titel, Vergleichsschalter rechts) und die zwei Spuren (UI/RunTimeline.lua); Rückgabe: neues y
local function fillTimeline(record, reference, compare, order, y)
  axisTitle:ClearAllPoints()
  axisTitle:SetPoint("TOPLEFT", detail, "TOPLEFT", 0, -y - LINE_GAP)
  axisTitle:SetText(L.DUNGEON_RUNS_AXIS)
  compareLabel:SetText(L.DUNGEON_RUNS_COMPARE)
  layoutToggles(compareTabs, state.compare, "TOPRIGHT", detail, "TOPRIGHT", 0, -y, LINE_GAP)
  for index = #compareTabs, 1, -1 do  -- Schalter rechts bündig, Beschriftung links davon
    compareTabs[index]:ClearAllPoints()
    if index == #compareTabs then
      compareTabs[index]:SetPoint("TOPRIGHT", detail, "TOPRIGHT", 0, -y)
    else
      compareTabs[index]:SetPoint("RIGHT", compareTabs[index + 1], "LEFT", -LINE_GAP, 0)
    end
  end
  compareLabel:ClearAllPoints()
  compareLabel:SetPoint("RIGHT", compareTabs[1], "LEFT", -GAP, 0)
  y = y + FILTER_HEIGHT + GAP
  return timeline:Set(record, reference, L[compare.label], order, 0, y) + SECTION_GAP
end

local function renderDetail(records, index)
  local record = records and records[index]
  local hasRecord = record ~= nil
  emptyText:SetShown(not hasRecord)
  -- Läufe da, aber der Filter (Dungeons/Raids) lässt keinen übrig: anderer Text als "noch keine Läufe"
  emptyText:SetText(records and #records > 0 and L.DUNGEON_RUNS_EMPTY_FILTER or L.DUNGEON_RUNS_EMPTY)
  for _, part in ipairs({ runName, runInfo, runTime, runDelta, endBossPortrait, factTop, factBottom, axisTitle,
    compareLabel, tabsLine, recapButton }) do
    part:SetShown(hasRecord)
  end
  for _, tile in ipairs(tiles) do tile:SetShown(hasRecord) end
  for _, tab in ipairs(compareTabs) do tab:SetShown(hasRecord) end
  for _, tab in ipairs(contentTabs) do tab:SetShown(hasRecord) end
  if not hasRecord then
    for _, row in ipairs(bossRows) do row:Hide() end
    lootList:Hide()
    timeline:Hide()
    tableHeader:Hide()
    detail:SetHeight(1)
    return
  end
  local compare = state.compare == InstanceRuns.LAST and COMPARES[2] or COMPARES[1]
  local reference = InstanceRuns.Reference(records, index, compare.id)
  local order = bossOrder(record)
  recapButton:SetText(L.DUNGEON_RECAP_BUTTON)
  recapButton:SetWidth(recapButton:GetTextWidth() + Widgets.BUTTON_TEXT_PADDING)
  recapButton:SetEnabled(record.isCurrent or InstanceRuns.IsCompleted(record))
  fillHero(record, reference, compare, order)
  -- Name und Meta bekommen den Platz neben dem Porträt bis zur Zeit
  local timeWidth = math.max(runTime:GetStringWidth() or 0, runDelta:GetStringWidth() or 0)
  runName:SetWidth(math.max(1, DETAIL_WIDTH - HERO_PORTRAIT_SIZE - GAP - LINE_GAP - timeWidth - GAP))
  runInfo:SetWidth(runName:GetWidth())
  local y = HERO_HEIGHT + SECTION_GAP
  -- Werte-Zeile
  factTop:ClearAllPoints()
  factTop:SetPoint("TOPLEFT", detail, "TOPLEFT", 0, -y)
  factTop:SetSize(DETAIL_WIDTH, BORDER)
  factBottom:ClearAllPoints()
  factBottom:SetPoint("TOPLEFT", detail, "TOPLEFT", 0, -y - FACT_HEIGHT)
  factBottom:SetSize(DETAIL_WIDTH, BORDER)
  fillTiles(record)
  for number, tile in ipairs(tiles) do
    tile:ClearAllPoints()
    tile:SetPoint("TOPLEFT", detail, "TOPLEFT", (number - 1) * FACT_WIDTH, -y)
  end
  y = y + FACT_HEIGHT + SECTION_GAP
  y = fillTimeline(record, reference, compare, order, y)
  -- Reiter Bosse / Beute
  local windowEnd = InstanceRuns.WindowEnd(records, index)
  local items = InstanceRuns.Loot(state.characterKey, record, windowEnd)
  contentTabs[1].countText = colored("note", tostring(#order + #InstanceBosses.Rares(record)))
  contentTabs[2].countText = colored("note", tostring(#items))
  layoutToggles(contentTabs, state.tab, "TOPLEFT", detail, "TOPLEFT", 0, -y, SECTION_GAP)
  tabsLine:ClearAllPoints()
  tabsLine:SetPoint("TOPLEFT", detail, "TOPLEFT", 0, -y - FILTER_HEIGHT)
  tabsLine:SetSize(DETAIL_WIDTH, BORDER)
  y = y + FILTER_HEIGHT + GAP
  if state.tab == TAB_BOSSES then
    lootList:Hide()
    y = fillBosses(record, reference, compare, InstanceRuns.BossXp(state.characterKey, record, windowEnd), order,
      nextBossOf(record, order), y)
  else
    for _, row in ipairs(bossRows) do row:Hide() end
    tableHeader:Hide()
    y = lootList:Set(items, Format.NameWithoutRealm(state.characterKey), 0, y)
  end
  detail:SetHeight(math.max(1, y))
end

---------------------------------------------------------------------------
-- Gesamtstand
---------------------------------------------------------------------------
local selectedIsCurrent = false

refresh = function()
  if not state.characterKey then return end
  title:SetTitle(L.DUNGEON_RUNS_TITLE)
  layoutToggles(filterTabs, state.filter, "TOPLEFT", panel, "TOPLEFT", PAD_X, -TABS_TOP)
  local records = ns.History.GetInstanceLog(state.characterKey)
  local indices = visibleIndices(records)
  local selectedIndex
  for _, index in ipairs(indices) do
    if records[index].time == state.selected then selectedIndex = index break end
  end
  selectedIndex = selectedIndex or indices[1]
  state.selected = selectedIndex and records[selectedIndex].time or nil
  selectedIsCurrent = selectedIndex ~= nil and records[selectedIndex].isCurrent == true
  windowHeader.actions:SetWidth(guideButton:IsShown() and guideButton:GetWidth() or 1)
  renderList(records, indices, selectedIndex)
  renderDetail(records, selectedIndex)
end

-- Fenster für einen Charakter öffnen (Standard: eingeloggter), recordTime = vorgewählter Lauf (time des Eintrags)
function InstanceRunWindow.Show(characterKey, recordTime)
  if not ns.db then return end
  state.characterKey = characterKey or ns.characterKey
  state.selected = recordTime
  if recordTime then state.filter = ALL end
  refresh()
  listArea:ScrollTo(0)
  detailArea:ScrollTo(0)
  panel:Show()
end

function InstanceRunWindow.Toggle()
  if panel:IsShown() then panel:Hide() else InstanceRunWindow.Show() end
end

function InstanceRunWindow.IsShown()
  return panel:IsShown()
end

-- Test-Zugriff: gewählter Lauf, Werte (tiles: Bosse, Tode, Kills, XP/h, Geld, Quests), Heldenband, Bosszeilen, Beutezeilen,
-- Zeitachse (tracks mit markers)
function InstanceRunWindow.Parts()
  return { selected = state.selected, tiles = tiles, bossRows = bossRows, lootRows = lootList.rows, listRows = listRows,
    info = runInfo, time = runTime, delta = runDelta, endBossPortrait = endBossPortrait, recapButton = recapButton,
    compareTabs = compareTabs, tracks = timeline.tracks, tabs = contentTabs, state = state }
end

function InstanceRunWindow.SetCompare(id)
  state.compare = id
  refresh()
end

function InstanceRunWindow.SetFilter(id)
  state.filter, state.selected = id, nil
  refresh()
end

function InstanceRunWindow.SetTab(id)
  state.tab = id
  refresh()
end

local sinceUpdate = 0
ns.SetUpdateScript(panel, "InstanceRunWindow", function(_, elapsed)
  sinceUpdate = sinceUpdate + elapsed
  if sinceUpdate < UPDATE_INTERVAL or not selectedIsCurrent then return end
  sinceUpdate = 0
  refresh()
end)

ns.RegisterApply(function()
  if panel:IsShown() then refresh() end
end)
