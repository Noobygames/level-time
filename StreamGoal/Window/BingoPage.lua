-- Reiter "Bingo" im Fenster /sg (Roadmap 431): Schein selbst füllen. Links Größe und Raster des Entwurfs (Feld anklicken
-- = auswählen, Rechtsklick = leeren), rechts alle Ziele zur Wahl (mitgelieferte und eigene, TableView mit Filter); ein
-- Klick auf ein Ziel setzt es ins gewählte Feld und springt zum nächsten leeren. Darunter die Knopfzeile: links
-- "Neues Ziel fürs Feld" (Ziel jeder Art, auch Freitext, über das Formular im Reiter "Ziele",
-- BingoEditor.NewGoalForCell) und "Alle leeren" (mit Rückfrage), rechts die Hauptaktion "Schein anlegen" (leere Felder
-- werden zufällig); darunter die Fehlerzeile und die Warnung, wenn der Pool weniger Einträge als Felder hat. Die
-- Erklärung steht im "?" der Überschrift.
-- Entwurf in StreamGoalDB.bingoDraft = { size = 3|5, picks = { [Feld] = Pool-Schlüssel } } (bleibt über /reload).
local _, ns = ...
local LT = ns.LT
local Goals = ns.Goals
local Bingo = ns.Bingo
local Pool = ns.Pool
local Manager = ns.Manager
local L = ns.L
local Widgets = LT.Widgets
local Theme = LT.Theme

local BingoEditor = {}
ns.BingoEditor = BingoEditor

local SIZE_TABS_TOP = -24
local TAB_GAP = 16
local GRID_TOP = -48
local GRID_SIDE = 260
local CELL_GAP = Widgets.LINE_GAP
local CELL_TEXT_INSET = Widgets.LINE_GAP
local COLUMN_GAP = Widgets.SECTION_GAP
local TABLE_HEIGHT = 330
local CONTROLS_GAP = Widgets.GROUP_GAP
local ERROR_HEIGHT = 20         -- Fehlerzeile zwischen Knöpfen und Warnung
local ALPHA = { selected = 0.6, picked = 0.45, random = 0.85, free = 0.55 }
local CELL_COLORS = { selected = "accent", picked = "info", random = "surface", free = "success" }
local SIZE_LABELS = { [3] = "SG_BINGO_3", [5] = "SG_BINGO_5" }

local page = Manager.AddPage({
  key = "bingo", label = "SG_TAB_BINGO", settingsPage = ns.SETTINGS_PAGES.BINGO,
  render = function() BingoEditor.Render() end,
})

local header = Widgets.CreateSectionHeader(page)
header:SetPoint("TOPLEFT")
header:SetPoint("TOPRIGHT")
header:SetHelp(function() return L.SG_BINGO_EDIT_TITLE end, function() return L.SG_BINGO_EDIT_HINT end)

local selected = 1

local function draft()
  local db = ns.db
  db.bingoDraft = type(db.bingoDraft) == "table" and db.bingoDraft or {}
  local value = db.bingoDraft
  if value.size ~= 3 and value.size ~= 5 then value.size = Bingo.SIZES[1] end
  value.picks = type(value.picks) == "table" and value.picks or {}
  return value
end
BingoEditor.Draft = draft

local function cellCount()
  return draft().size * draft().size
end

-- Felder ohne die freie Mitte (so viele Einträge braucht ein Schein ohne Wiederholung)
local function playableCells()
  local size, count = draft().size, 0
  for index = 1, cellCount() do
    if not Bingo.IsFreeCell(size, index) then count = count + 1 end
  end
  return count
end

-- Nächstes Feld ohne Wahl ab from (ohne freie Mitte), sonst from
local function nextOpen(from)
  local size, picks = draft().size, draft().picks
  for step = 0, cellCount() - 1 do
    local index = (from - 1 + step) % cellCount() + 1
    if not picks[index] and not Bingo.IsFreeCell(size, index) then return index end
  end
  return from
end

---------------------------------------------------------------------------
-- Raster
---------------------------------------------------------------------------
local cells = {}

-- Feld wählen bzw. leeren (auch für Tests)
function BingoEditor.Select(index)
  if Bingo.IsFreeCell(draft().size, index) then return end
  selected = index
  BingoEditor.Render()
end

function BingoEditor.ClearCell(index)
  draft().picks[index or selected] = nil
  BingoEditor.Render()
end

local function cellAt(index)
  if cells[index] then return cells[index] end
  local cell = CreateFrame("Frame", "StreamGoalBingoEditorCell" .. index, page)
  cell.back = cell:CreateTexture(nil, "BACKGROUND")
  cell.back:SetAllPoints()
  cell.text = cell:CreateFontString(nil, "OVERLAY", Theme.Font("small"))
  cell.text:SetPoint("TOPLEFT", CELL_TEXT_INSET, -CELL_TEXT_INSET)
  cell.text:SetPoint("BOTTOMRIGHT", -CELL_TEXT_INSET, CELL_TEXT_INSET)
  cell.text:SetJustifyH("CENTER")
  cell.text:SetJustifyV("MIDDLE")
  cell:EnableMouse(true)
  cell:SetScript("OnMouseUp", function(_, mouseButton)
    if mouseButton == "RightButton" then BingoEditor.ClearCell(index) else BingoEditor.Select(index) end
  end)
  Widgets.AttachTooltip(cell, function() return cell.fullText or "" end, function() return L.SG_BINGO_EDIT_CELL_TIP end)
  cells[index] = cell
  return cell
end

local function paint(cell, kind, text)
  local color = Theme.COLORS[CELL_COLORS[kind]]
  cell.back:SetColorTexture(color[1], color[2], color[3], ALPHA[kind])
  cell.text:SetText(text)
  cell.text:SetTextColor(Theme.RGB(kind == "random" and "muted" or "text"))
  cell.fullText = text
end

local function renderGrid()
  local size, picks = draft().size, draft().picks
  local side = (GRID_SIDE - (size - 1) * CELL_GAP) / size
  for index = 1, math.max(cellCount(), #cells) do
    if index <= cellCount() then
      local cell = cellAt(index)
      local row, column = math.floor((index - 1) / size), (index - 1) % size
      cell:SetSize(side, side)
      cell:ClearAllPoints()
      cell:SetPoint("TOPLEFT", column * (side + CELL_GAP), GRID_TOP - row * (side + CELL_GAP))
      cell:Show()
      local item = picks[index] and Pool.Get(picks[index])
      if Bingo.IsFreeCell(size, index) then
        paint(cell, "free", L.SG_BINGO_FREE)
      elseif index == selected then
        paint(cell, "selected", item and Pool.Title(item) or L.SG_BINGO_RANDOM)
      elseif item then
        paint(cell, "picked", Pool.Title(item))
      else
        paint(cell, "random", L.SG_BINGO_RANDOM)
      end
    elseif cells[index] then
      cells[index]:Hide()
    end
  end
end

-- Größe: Reiter "3 × 3" und "5 × 5"
local sizeTabs = {}
for _, size in ipairs(Bingo.SIZES) do
  local tab = Widgets.CreateTab(page, Theme.Font("body"), function() BingoEditor.SetSize(size) end)
  Widgets.AttachTooltip(tab, function() return L[SIZE_LABELS[size]] end, function() return L.SG_BINGO_SIZE_TIP end)
  sizeTabs[size] = tab
end

function BingoEditor.SetSize(size)
  local value = draft()
  if value.size == size then return end
  value.size = size
  for index in pairs(value.picks) do
    if index > size * size or Bingo.IsFreeCell(size, index) then value.picks[index] = nil end
  end
  selected = nextOpen(1)
  BingoEditor.Render()
end

---------------------------------------------------------------------------
-- Ziele zur Wahl (rechts)
---------------------------------------------------------------------------
-- Ziel ins gewählte Feld, dann zum nächsten leeren Feld
function BingoEditor.Assign(key)
  local value = draft()
  if Bingo.IsFreeCell(value.size, selected) then selected = nextOpen(1) end
  value.picks[selected] = key
  selected = nextOpen(selected)
  BingoEditor.Render()
end

local candidates = LT.TableView.Create({
  tab = "SG_TAB_BINGO",
  columns = {
    { header = "SG_COL_GOAL", width = 214 + Manager.EXTRA_WIDTH, align = "LEFT", value = function(item) return Pool.Title(item) end },
    { header = "SG_COL_SOURCE", width = 90, align = "LEFT", value = Pool.SourceText },
  },
  records = function() return Pool.Items() end,
  footer = function(_, records) return { string.format(L.SG_BINGO_EDIT_FOOTER, #records) } end,
  rowColor = function(item) return item.premade and Theme.COLORS.text or Theme.COLORS.accent end,
  onRowClick = function(item, mouseButton)
    if mouseButton ~= "RightButton" then BingoEditor.Assign(item.key) end
  end,
  rowTooltip = function(item) return Manager.PoolRowTip(item, { string.format(L.SG_BINGO_ROW_TIP, selected) }) end,
  hint = "SG_BINGO_EDIT_TABLE_HINT",
})

local tableWidth = Manager.PAGE_WIDTH - GRID_SIDE - COLUMN_GAP
local holder = CreateFrame("Frame", nil, page)
holder:SetPoint("TOPLEFT", GRID_SIDE + COLUMN_GAP, -Manager.HEADER_HEIGHT)
holder:SetSize(tableWidth, TABLE_HEIGHT)
local candidateTable = candidates.Create(holder, tableWidth, TABLE_HEIGHT)
BingoEditor.table = candidateTable

---------------------------------------------------------------------------
-- Unten: Knopfzeile, Fehler und Warnung
---------------------------------------------------------------------------
local controlsTop = -Manager.HEADER_HEIGHT - TABLE_HEIGHT - CONTROLS_GAP

local errorLine = Manager.CreateErrorLine(page)
BingoEditor.errorLine = errorLine  -- Tests: gezeigter Fehler

-- Schein aus dem Entwurf anlegen; der Entwurf wird danach geleert
function BingoEditor.CreateBoard()
  local value = draft()
  local board, err = Bingo.CreateBoard(value.size, value.picks)
  if not board then
    Manager.ShowError(errorLine, err)
    return nil
  end
  Manager.ShowError(errorLine, nil)
  value.picks = {}
  selected = nextOpen(1)
  ns.Print(string.format(L.SG_CHAT_ADDED, Goals.Title(board)))
  BingoEditor.Render()
  return board
end

-- Alle Felder des Entwurfs leeren (mit Rückfrage; ein einzelnes Feld leert der Rechtsklick darauf)
function BingoEditor.ClearAll()
  draft().picks = {}
  selected = nextOpen(1)
  BingoEditor.Render()
end

local confirmClearAll = Widgets.ConfirmPopup("STREAMGOAL_BINGO_CLEAR", "SG_BINGO_CONFIRM_CLEAR", function()
  BingoEditor.ClearAll()
end)

local createButton = Manager.CreateButton(page, "SG_BINGO_EDIT_CREATE", function() BingoEditor.CreateBoard() end)
createButton:SetPrimary(true)
local clearAllButton = Manager.CreateButton(page, "SG_BINGO_EDIT_CLEAR_ALL", function() confirmClearAll() end)

-- Ziel anderer Art fürs gewählte Feld (UX G4): der Reiter "Ziele" mit allen Arten öffnet sich im Vorlagen-Modus; seine
-- Hauptaktion speichert die Vorlage, setzt sie hier ins Feld (dann das nächste leere) und kehrt zurück. So bleibt es
-- bei einem Formular für alle Arten, statt die Felder jeder Art auf der vollen Bingo-Seite zu wiederholen; auch ein
-- freier Text ist dort die Art "Freitext".
function BingoEditor.NewGoalForCell()
  Manager.StartTemplate({
    title = "SG_BINGO_TEMPLATE_TITLE",
    button = "SG_BINGO_TEMPLATE_SAVE",
    returnPage = "bingo",
    onSaved = function(entry) BingoEditor.Assign(Pool.OwnKey(entry.id)) end,
  })
end

local newGoalButton = Manager.CreateButton(page, "SG_BINGO_NEW_GOAL", function() BingoEditor.NewGoalForCell() end)
BingoEditor.newGoalButton = newGoalButton

errorLine:SetPoint("TOPLEFT", 0, controlsTop - Manager.ROW - 2)
-- Warnung (bleibt sichtbar, kein Tooltip): reicht der Pool nicht für alle Felder (5 × 5 ohne eigene Vorlagen)
local warning = page:CreateFontString(nil, "OVERLAY", Theme.Font("body"))
warning:SetTextColor(Theme.RGB("warning"))
warning:SetJustifyH("LEFT")
warning:SetWidth(Manager.PAGE_WIDTH)
warning:SetPoint("TOPLEFT", 0, controlsTop - Manager.ROW - 2 - ERROR_HEIGHT)
BingoEditor.warning = warning

-- Text der Warnung; leer, wenn der Pool reicht
function BingoEditor.WarningText()
  local available = #Pool.Items()
  if available < playableCells() then
    return string.format(L.SG_BINGO_POOL_SMALL, available, playableCells())
  end
  return ""
end

function BingoEditor.Render()
  if not ns.db then return end
  header:SetText(L.SG_BINGO_EDIT_TITLE)
  local left = 0
  for _, size in ipairs(Bingo.SIZES) do
    local tab = sizeTabs[size]
    tab:SetLabel(L[SIZE_LABELS[size]])
    tab:SetActive(draft().size == size)
    tab:ClearAllPoints()
    tab:SetPoint("TOPLEFT", left, SIZE_TABS_TOP)
    left = left + tab:GetWidth() + TAB_GAP
  end
  if selected > cellCount() or Bingo.IsFreeCell(draft().size, selected) then selected = nextOpen(1) end
  renderGrid()
  Manager.SetLabels({ createButton, clearAllButton, newGoalButton })
  Manager.AlignRight({ createButton }, page, "TOPRIGHT", controlsTop)
  newGoalButton:ClearAllPoints()
  newGoalButton:SetPoint("TOPLEFT", 0, controlsTop)
  clearAllButton:ClearAllPoints()
  clearAllButton:SetPoint("LEFT", newGoalButton, "RIGHT", Manager.BUTTON_GAP, 0)
  warning:SetText(BingoEditor.WarningText())
  candidateTable:Render(nil, false, true)
end

-- Gewähltes Feld (Tests)
function BingoEditor.Selected()
  return selected
end

-- Knöpfe der Aktionszeile (Tests: Überlappung), links "Neues Ziel fürs Feld"
function BingoEditor.Buttons()
  return { newGoalButton, clearAllButton, createButton }
end
