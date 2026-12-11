-- Verlauf von Battle Time allein (ohne Level Time): ein Fenster mit Charakter-Auswahl und zwei Reitern, Partien (Klick
-- auf eine Zeile zeigt alle Werte der Partie) und Bilanz je Schlachtfeld. Spalten und Daten stehen in
-- BattlegroundTables.lua (mit Level Time liegen sie dort in dessen Historie). Über der Tabelle stehen Siegquote-Kacheln
-- der meistgespielten Schlachtfelder (LT-648); "Verlauf leeren" löscht den Verlauf des gewählten Charakters nach Rückfrage.
local _, ns = ...
if ns.HOSTED then return end
local L = ns.L
local Widgets = ns.Widgets
local Theme = ns.Theme
local Tables = ns.BattlegroundTables

local CONTENT_WIDTH, CONTENT_HEIGHT = 960, 560  -- DESIGN.md: großes Fenster
local TABLE_LAYOUT = { rowHeight = 24, fill = true }
local MARGIN = 16
local CHARACTER_ROW_TOP = -44
local TABS_TOP = -72
local TILES_TOP = -98
local TILE_COUNT = 4
local TILE_HEIGHT = 54
local TILE_GAP = 8
local TILE_PADDING = 8
local TILE_BACKGROUND_ALPHA = 0.9
local CONTENT_TOP = TILES_TOP - TILE_HEIGHT - TILE_GAP
local BUTTON_HEIGHT = 20
local CHARACTER_BUTTON_MIN_WIDTH = 200
local TAB_GAP = 12
local HEADER_BUTTON_MIN_WIDTH = 90
local DETAIL_ROW_HEIGHT = 32  -- DESIGN.md: Listenzeile 32
local DETAIL_BUTTON_HEIGHT = 28  -- DESIGN.md: Controls 28 (kompakt)
local DETAIL_ROWS_TOP = -40  -- unter Titel und Zurück-Knopf
local DETAIL_BACKGROUND_ALPHA = 0.97
local DETAIL_LABEL_WIDTH = 200  -- Mindestbreite der Beschriftungsspalte; längere Texte (fr/es) schieben die Werte weiter
local DETAIL_LABEL_GAP = 12
local UPDATE_INTERVAL = 1  -- Sekunden; eine laufende Partie erscheint, sobald sie gespeichert ist

local HistoryWindow = {}
ns.BattlegroundHistoryWindow = HistoryWindow

local panel = Widgets.CreatePanel(ns.GlobalName("History"), 0.95)
panel:SetSize(CONTENT_WIDTH + 2 * MARGIN, -CONTENT_TOP + CONTENT_HEIGHT + MARGIN)
panel:SetPoint("CENTER", UIParent, "CENTER", 40, -40)
panel:SetFrameStrata("DIALOG")
panel:SetScript("OnDragStart", panel.StartMoving)
panel:SetScript("OnDragStop", panel.StopMovingOrSizing)
panel:Hide()
table.insert(UISpecialFrames, ns.GlobalName("History"))  -- mit ESC schließen

local header = Widgets.CreateWindowHeader(panel, "")
header:SetIcon("Interface\\Icons\\INV_Misc_ScrollUnrolled01")

local content = CreateFrame("Frame", nil, panel)
content:SetSize(CONTENT_WIDTH, CONTENT_HEIGHT)
content:SetPoint("TOPLEFT", MARGIN, CONTENT_TOP)

local selectedCharacter  -- Schlüssel "Name-Realm"; nil = eingeloggter Charakter
local views = {}         -- { tab = Locale-Key, frame, button }
local selectedView
local detail             -- Detailansicht einer Partie (unten)
local refresh

---------------------------------------------------------------------------
-- Charakter-Auswahl
---------------------------------------------------------------------------
local function characterKeys()
  local keys = {}
  for key in pairs(BattleTimeDB and BattleTimeDB.characters or {}) do table.insert(keys, key) end
  table.sort(keys, function(a, b)
    if (a == ns.characterKey) ~= (b == ns.characterKey) then return a == ns.characterKey end
    return a < b
  end)
  return keys
end

local DROPDOWN_ARROW = "Interface\\Buttons\\Arrow-Down-Up"
local DROPDOWN_ARROW_SIZE = 14
local DROPDOWN_ARROW_INSET = 6

local characterButton
characterButton = Widgets.CreateButton(panel, CHARACTER_BUTTON_MIN_WIDTH, BUTTON_HEIGHT, function()
  if ns.Dropdown.IsOpen() then return ns.Dropdown.Close() end
  local entries = {}
  for index, key in ipairs(characterKeys()) do entries[index] = { key = key, text = key } end
  ns.Dropdown.Open(characterButton, { entries = entries, current = selectedCharacter or ns.characterKey,
    onPick = function(key)
      selectedCharacter = key
      detail:Hide()  -- Partie des vorigen Charakters
      refresh()
    end })
end)
characterButton:SetPoint("TOPLEFT", MARGIN, CHARACTER_ROW_TOP)
local arrow = characterButton:CreateTexture(nil, "OVERLAY")
arrow:SetTexture(DROPDOWN_ARROW)
arrow:SetSize(DROPDOWN_ARROW_SIZE, DROPDOWN_ARROW_SIZE)
arrow:SetPoint("RIGHT", -DROPDOWN_ARROW_INSET, 0)
characterButton.label:ClearAllPoints()
characterButton.label:SetPoint("CENTER", -DROPDOWN_ARROW_SIZE / 2, 0)
Widgets.AttachTooltip(characterButton, function() return L.HISTORY end, function() return L.HISTORY_CHARACTER_LIST_TIP end)
panel:HookScript("OnHide", function() ns.Dropdown.Close() end)

-- Knopf "Einstellungen" im Fensterkopf
local settingsButton = Widgets.CreateButton(header.actions, HEADER_BUTTON_MIN_WIDTH, 24, function() ns.ShowOptionsPage() end)
settingsButton:SetPoint("RIGHT")
Widgets.AttachTooltip(settingsButton, function() return L.SETTINGS end, function() return L.BT_SETTINGS_TIP end)

---------------------------------------------------------------------------
-- Siegquote-Kacheln über der Tabelle: Schlachtfeld und "x von y gewonnen, z %"
---------------------------------------------------------------------------
local tiles = {}
local tileWidth = (CONTENT_WIDTH - (TILE_COUNT - 1) * TILE_GAP) / TILE_COUNT
for index = 1, TILE_COUNT do
  local tile = CreateFrame("Frame", nil, panel)
  tile:SetSize(tileWidth, TILE_HEIGHT)
  tile:SetPoint("TOPLEFT", MARGIN + (index - 1) * (tileWidth + TILE_GAP), TILES_TOP)
  tile.background = tile:CreateTexture(nil, "BACKGROUND")
  tile.background:SetAllPoints()
  tile.title = tile:CreateFontString(nil, "OVERLAY", Theme.Font("body"))
  tile.title:SetPoint("TOPLEFT", TILE_PADDING, -TILE_PADDING)
  tile.title:SetPoint("TOPRIGHT", -TILE_PADDING, -TILE_PADDING)
  tile.title:SetJustifyH("LEFT")
  tile.title:SetMaxLines(1)
  tile.title:SetTextColor(Theme.RGB("accent"))
  tile.value = tile:CreateFontString(nil, "OVERLAY", Theme.Font("body"))
  tile.value:SetPoint("TOPLEFT", tile.title, "BOTTOMLEFT", 0, -2)
  tile.value:SetPoint("TOPRIGHT", tile.title, "BOTTOMRIGHT", 0, -2)
  tile.value:SetJustifyH("LEFT")
  tile.value:SetMaxLines(2)
  tile:Hide()
  tiles[index] = tile
end

-- Kacheln nur neu berechnen, wenn sich Charakter oder Partienzahl ändern (Summaries geht über alle Partien);
-- force bei refresh (Sprache, Einstellungen)
local tilesSignature
local function updateTiles(force)
  local characterKey = selectedCharacter or ns.characterKey
  local signature = characterKey .. "#" .. #ns.BattlegroundHistory.GetAll(characterKey)
  if not force and signature == tilesSignature then return end
  tilesSignature = signature
  local data = Tables.WinRateTiles(characterKey)
  for index, tile in ipairs(tiles) do
    local entry = data[index]
    if entry then
      local red, green, blue = Theme.RGB("surface")
      tile.background:SetColorTexture(red, green, blue, TILE_BACKGROUND_ALPHA)
      tile.title:SetText(entry.map)
      tile.value:SetText(entry.text)
    end
    tile:SetShown(entry ~= nil)
  end
end

-- Knopf "Verlauf leeren" (Rückfrage, dann Verlauf des gewählten Charakters löschen)
local confirmClear = Widgets.ConfirmPopup("BATTLETIME_CLEAR_HISTORY", "HISTORY_BG_CLEAR_CONFIRM", function(characterKey)
  ns.BattlegroundHistory.Clear(characterKey)
  detail:Hide()
  refresh()
end)
local clearButton = Widgets.CreateButton(panel, HEADER_BUTTON_MIN_WIDTH, BUTTON_HEIGHT, function()
  local key = selectedCharacter or ns.characterKey
  confirmClear(key, key)
end)
clearButton:SetPoint("TOPRIGHT", -MARGIN, CHARACTER_ROW_TOP)
Widgets.AttachTooltip(clearButton, function() return L.HISTORY_BG_CLEAR end, function() return L.HISTORY_BG_CLEAR_TIP end)

---------------------------------------------------------------------------
-- Detailansicht: alle Werte einer Partie, je Zeile ein Spaltenkopf der Partien-Tabelle mit seinem Zellentext
---------------------------------------------------------------------------
detail = CreateFrame("Frame", nil, content)
detail:SetAllPoints(content)
detail:SetFrameLevel(content:GetFrameLevel() + 20)
detail:EnableMouse(true)  -- verdeckt die Tabelle darunter
detail:Hide()
local detailBackground = detail:CreateTexture(nil, "BACKGROUND")
detailBackground:SetAllPoints()
do
  local red, green, blue = Theme.RGB("surface")
  detailBackground:SetColorTexture(red, green, blue, DETAIL_BACKGROUND_ALPHA)
end
detail.title = detail:CreateFontString(nil, "OVERLAY", Theme.Font("heading"))
detail.title:SetTextColor(Theme.RGB("accent"))
detail.title:SetPoint("TOPLEFT", 0, -4)
detail.backButton = Widgets.CreateButton(detail, HEADER_BUTTON_MIN_WIDTH, DETAIL_BUTTON_HEIGHT, function() detail:Hide() end)
detail.backButton:SetPoint("TOPRIGHT", -MARGIN, 0)
Widgets.AttachTooltip(detail.backButton, function() return L.BT_BACK end, function() return L.BT_BACK_TIP end)
detail.rows = {}
for index = 1, #Tables.COLUMNS do
  local y = DETAIL_ROWS_TOP - (index - 1) * DETAIL_ROW_HEIGHT
  local label = detail:CreateFontString(nil, "OVERLAY", Theme.Font("body"))
  label:SetPoint("TOPLEFT", 0, y)
  label:SetTextColor(Theme.RGB("labelText"))
  local value = detail:CreateFontString(nil, "OVERLAY", Theme.Font("body"))
  detail.rows[index] = { label = label, value = value, y = y }
end

local shownRecord
local function fillDetail()
  if not shownRecord then return end
  Widgets.SetButtonText(detail.backButton, L.BT_BACK, HEADER_BUTTON_MIN_WIDTH)
  detail.title:SetText(shownRecord.map or "-")
  local labelWidth = DETAIL_LABEL_WIDTH
  for index, column in ipairs(Tables.COLUMNS) do
    detail.rows[index].label:SetText(L[column.header])
    detail.rows[index].value:SetText(column.value(shownRecord))
    labelWidth = math.max(labelWidth, (detail.rows[index].label:GetStringWidth() or 0) + DETAIL_LABEL_GAP)
  end
  for _, row in ipairs(detail.rows) do
    row.value:ClearAllPoints()
    row.value:SetPoint("TOPLEFT", labelWidth, row.y)
  end
end

local function showDetail(record, mouseButton)
  if mouseButton ~= "LeftButton" then return end
  shownRecord = record
  fillDetail()
  detail:Show()
end
detail:SetScript("OnHide", function() shownRecord = nil end)

---------------------------------------------------------------------------
-- Reiter: Partien, Bilanz
---------------------------------------------------------------------------
local function addView(tab, definition)
  definition.tab = tab
  local view = { tab = tab }
  view.frame = ns.TableView.Create(definition).Create(content, CONTENT_WIDTH, CONTENT_HEIGHT, TABLE_LAYOUT)
  view.frame:Hide()
  view.button = Widgets.CreateTab(panel, "GameFontNormal", function()
    selectedView = view
    detail:Hide()
    refresh()
  end, true)
  if #views == 0 then
    view.button:SetPoint("TOPLEFT", MARGIN, TABS_TOP)
  else
    view.button:SetPoint("LEFT", views[#views].button, "RIGHT", TAB_GAP, 0)
  end
  Widgets.AttachTooltip(view.button, function() return L[tab] end, function() return L[tab .. "_TIP"] end)
  table.insert(views, view)
  selectedView = selectedView or view
end

addView("HISTORY_TAB_BATTLEGROUNDS", { columns = Tables.COLUMNS, records = Tables.Records, footer = Tables.Footer,
  onRowClick = showDetail,
  presets = {
    { label = "HISTORY_PRESET_CORE", columns = { "HISTORY_WHEN", "HISTORY_BG_MAP", "HISTORY_BG_RESULT", "HISTORY_BG_SCORE",
      "HISTORY_BG_DURATION", "HISTORY_HONOR", "HISTORY_BG_MARKS" } },
    { label = "BT_PRESET_COMBAT", columns = { "HISTORY_WHEN", "HISTORY_BG_MAP", "BG_COL_KB", "HISTORY_DEATHS",
      "HISTORY_BG_HK", "BG_COL_DAMAGE", "BG_COL_HEALING" } },
    { label = "BT_PRESET_REWARDS", columns = { "HISTORY_WHEN", "HISTORY_BG_MAP", "HISTORY_HONOR", "HISTORY_BG_MARKS",
      "HISTORY_REPUTATION" } },
  },
  })
addView("HISTORY_TAB_BG_SUMMARY", { columns = Tables.SUMMARY_COLUMNS, records = Tables.Summaries, footer = Tables.SummaryFooter })

---------------------------------------------------------------------------
-- Aufbau
---------------------------------------------------------------------------
function refresh()
  if not ns.CharacterData(selectedCharacter or "") then selectedCharacter = ns.characterKey end
  header:SetTitle(ns.DISPLAY_NAME .. " - " .. L.HISTORY)
  Widgets.SetButtonText(settingsButton, L.SETTINGS, HEADER_BUTTON_MIN_WIDTH)
  Widgets.SetButtonText(clearButton, L.HISTORY_BG_CLEAR, HEADER_BUTTON_MIN_WIDTH)
  updateTiles(true)
  -- Breite folgt dem Text (lange Namen, fr/es), plus Platz für den Pfeil
  Widgets.SetButtonText(characterButton, string.format(L.HISTORY_CHARACTER_BUTTON, selectedCharacter),
    CHARACTER_BUTTON_MIN_WIDTH)
  characterButton:SetWidth(characterButton:GetWidth() + DROPDOWN_ARROW_SIZE)
  local changed = selectedView.rendered ~= selectedCharacter
  for _, view in ipairs(views) do
    view.button:SetLabel(L[view.tab])
    view.button:SetActive(view == selectedView)
    if view == selectedView then
      view.frame:Render(selectedCharacter, changed)
      view.frame:Show()
    else
      view.frame:Hide()
    end
  end
  selectedView.rendered = selectedCharacter
  fillDetail()
end

ns.SetUpdateScript(panel, "BattlegroundHistoryWindow", function(_, elapsed)
  HistoryWindow.sinceUpdate = (HistoryWindow.sinceUpdate or 0) + elapsed
  if HistoryWindow.sinceUpdate < UPDATE_INTERVAL then return end
  HistoryWindow.sinceUpdate = 0
  if detail:IsShown() then return end
  selectedView.frame:Render(selectedCharacter, false)
  updateTiles()
end)

ns.RegisterApply(function()
  if panel:IsShown() then refresh() end
end)

function HistoryWindow.Panel() return panel end
function HistoryWindow.Detail() return detail end

function ns.ShowHistory()
  if not ns.db then return end
  detail:Hide()
  refresh()
  panel:Show()
end

function ns.ToggleHistory()
  if panel:IsShown() then panel:Hide() else ns.ShowHistory() end
end
