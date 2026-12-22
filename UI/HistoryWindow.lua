-- Historie und Auswertung (Vorlage docs/clickdummy/project/HistoryV2.dc.html): Fenster mit Charakter-Auswahl, "..." und
-- Export im Kopf, links eine Navigationsliste (Liste links, Detail rechts), rechts eine Kennzahlen-Leiste über der gewählten
-- Ansicht (Ansichten liefern sie über frame:Kpis(), Tabellen aus ihrer Summenzeile, Diagramme aus ihren Werten).
-- Ansichten registrieren sich über HistoryWindow.AddView (HistoryTables.lua, HistoryCharts.lua, ...).
-- Ansichten mit gleicher group teilen sich einen Eintrag der Liste; die gewählte Gruppe klappt auf und zeigt ihre Ansichten
-- darunter (Ladereihenfolge). Die Gruppen stehen in der Reihenfolge von HistoryWindow.TAB_ORDER (unbekannte dahinter).
local _, ns = ...

ns.RegisterDefaults({
  settings = {
    historyTab = "",
  },
})
local L = ns.L
local Widgets = ns.Widgets
local History = ns.History

local HistoryWindow = {
  CONTENT_WIDTH = 752,   -- Platz, den jede Ansicht bekommt: Fenster 1000 breit (DESIGN.md groß) minus Navigation
  CONTENT_HEIGHT = 560,
  KPI_HEIGHT = 56,       -- Kennzahlen-Leiste über jeder Ansicht
  NAV_WIDTH = 176,       -- Navigationsliste links
  -- Tabellen der Historie: Listenzeilen (32), die Spalten füllen die Breite (TableView layout)
  -- (Export im Fensterkopf, Spaltenwahl in der Werkzeugzeile: noExport)
  TABLE_LAYOUT = { rowHeight = Widgets.ROW_LIST, fill = true, noExport = true },
  -- Hauptreiter (UX W13): wenige Gruppen statt einer Reihe gleichrangiger Einzeltabellen
  TAB_ORDER = { "HISTORY_GROUP_LEVELS", "HISTORY_GROUP_SESSIONS", "HISTORY_GROUP_JOURNAL", "HISTORY_GROUP_ANALYSIS",
    "HISTORY_TAB_CHARTS", "HISTORY_GROUP_SPEEDRUN", "HISTORY_TAB_CHARACTERS" },
  -- gemerkte Ansichten aus früheren Versionen (Einstellung historyTab) -> Ansicht, in die sie aufgegangen sind
  VIEW_ALIASES = {
    HISTORY_TAB_LEVEL_KILLS = "HISTORY_TAB_LEVELS", HISTORY_TAB_TIME_SPLIT = "HISTORY_TAB_LEVELS",
    HISTORY_TAB_XP_SOURCES = "HISTORY_TAB_LEVELS", HISTORY_TAB_SESSION_KILLS = "HISTORY_TAB_SESSIONS",
    HISTORY_TAB_ALTS = "HISTORY_TAB_CHARACTERS", HISTORY_TAB_COMPARE = "HISTORY_TAB_CHARACTERS",
    CHART_ZONE_XP_RATE = "CHART_LEVEL_TIME",
  },
}
ns.HistoryWindow = HistoryWindow

local MARGIN = Widgets.WINDOW_PAD_X  -- Rand links und rechts
local NAV_TOP = -(Widgets.HEADER_HEIGHT + Widgets.GROUP_GAP)  -- Navigation und Inhalt unter dem Kopf
local VIEW_HEIGHT = HistoryWindow.CONTENT_HEIGHT - HistoryWindow.KPI_HEIGHT - Widgets.GROUP_GAP  -- Ansicht unter der Leiste
local NAV_ROW_HEIGHT = Widgets.ROW_LIST
local NAV_INDENT = Widgets.SECTION_GAP  -- Ansichten einer aufgeklappten Gruppe rücken ein
local BUTTON_HEIGHT = Widgets.ROW_COMPACT
local CHARACTER_BUTTON_MIN_WIDTH = 160
local MENU_BUTTON_WIDTH = 34
local EXPORT_BUTTON_WIDTH = 70
local MENU_BUTTON_GAP = 6
local DROPDOWN_ARROW = "Interface\\Buttons\\Arrow-Down-Up"
local DROPDOWN_ARROW_SIZE = 14
local DROPDOWN_ARROW_INSET = 6
local UPDATE_INTERVAL = 1  -- Sekunden; hält laufende Einträge aktuell
local NAME_COLOR = ns.Theme.COLORS.text  -- Charaktername ohne bekannte Klasse

local panel = Widgets.CreatePanel(ns.GlobalName("History"), 0.95)
panel:SetSize(HistoryWindow.NAV_WIDTH + Widgets.SECTION_GAP + HistoryWindow.CONTENT_WIDTH + 2 * MARGIN,
  -NAV_TOP + HistoryWindow.CONTENT_HEIGHT + Widgets.WINDOW_PAD_Y)
panel:SetPoint("CENTER", UIParent, "CENTER", 40, -40)  -- versetzt zu den Einstellungen
panel:SetFrameStrata("DIALOG")
panel:SetScript("OnDragStart", panel.StartMoving)
panel:SetScript("OnDragStop", panel.StopMovingOrSizing)
panel:Hide()
table.insert(UISpecialFrames, ns.GlobalName("History"))  -- mit ESC schließen

local header = Widgets.CreateWindowHeader(panel, "")
header:SetIcon("Interface\\Icons\\INV_Misc_ScrollUnrolled01")  -- Verlauf

local content = CreateFrame("Frame", nil, panel)
content:SetSize(HistoryWindow.CONTENT_WIDTH, HistoryWindow.CONTENT_HEIGHT)
local kpiBar = Widgets.CreateKpiBar(content, HistoryWindow.CONTENT_WIDTH, HistoryWindow.KPI_HEIGHT)
kpiBar:SetPoint("TOPLEFT")
local body = CreateFrame("Frame", nil, content)  -- Eltern der Ansichten
body:SetSize(HistoryWindow.CONTENT_WIDTH, VIEW_HEIGHT)
body:SetPoint("BOTTOMLEFT")

-- Eintrag der Navigationsliste: entry = { tab = Locale-Key, members = { view, ... }, selected = view, tabButton }
local entries = {}
local entriesByGroup = {}
local selectedEntry
local selectedCharacter  -- Schlüssel "Name-Realm"; nil = eingeloggter Charakter
local rendered = {}      -- zuletzt angezeigte Ansicht und Charakter (Wechsel setzt den Bildlauf zurück)
local refresh            -- unten definiert

local function selectView(entry, view)
  selectedEntry = entry
  entry.selected = view
  ns.db.historyTab = view.tab  -- beim nächsten Öffnen wieder da; nur gemerkt, kein Apply aller Module nötig
  refresh()
end

-- Reiter und Ansicht zum Locale-Key einer Ansicht
local function findView(tabKey)
  tabKey = HistoryWindow.VIEW_ALIASES[tabKey] or tabKey
  for _, entry in ipairs(entries) do
    for _, view in ipairs(entry.members) do
      if view.tab == tabKey then return entry, view end
    end
  end
end

-- Zuletzt gewählte Ansicht (Einstellung historyTab, gespeichert ist der Key der Ansicht; die Keys blieben beim
-- Umgruppieren gleich) wieder auswählen; unbekannte Werte: erster Reiter
local function restoreView()
  local entry, view = findView(ns.db.historyTab)
  if entry then
    selectedEntry = entry
    entry.selected = view
  else
    selectedEntry = entries[1]
  end
end

-- Platz eines Hauptreiters in TAB_ORDER (unbekannte dahinter in Ladereihenfolge)
local function orderOf(tabKey)
  for index, key in ipairs(HistoryWindow.TAB_ORDER) do
    if key == tabKey then return index end
  end
  return #HistoryWindow.TAB_ORDER + 1
end

-- Neuen Eintrag nach TAB_ORDER einsortieren; die Reiterzeile folgt derselben Reihenfolge
local function insertEntry(entry)
  local position = #entries + 1
  for index, other in ipairs(entries) do
    if orderOf(entry.tab) < orderOf(other.tab) then
      position = index
      break
    end
  end
  table.insert(entries, position, entry)
end

local function createEntry(tabKey)
  local entry = { tab = tabKey, members = {} }
  entry.tabButton = Widgets.CreateTab(panel, "GameFontNormal", function()
    selectView(entry, entry.selected)
  end, true)
  Widgets.AttachTooltip(entry.tabButton, function() return L[entry.tab] end, function() return HistoryWindow.EntryTip(entry) end)
  insertEntry(entry)
  selectedEntry = entries[1]
  return entry
end

---------------------------------------------------------------------------
-- Ansichten
---------------------------------------------------------------------------

-- Text zu key, nil, wenn es ihn nicht gibt (L liefert für unbekannte Keys den Key selbst)
local function optionalText(key)
  local text = L[key]
  if text ~= key then return text end
  return nil
end

-- Tooltip eines Unterreiters (UX W23): <tab>_TIP, sonst der Hinweis der Ansicht (Graphen <tab>_HINT, Tabellen hint)
function HistoryWindow.ViewTip(view)
  local text = optionalText(view.tab .. "_TIP") or optionalText(view.tab .. "_HINT")
  if text then return text end
  local hint = view.hint
  if type(hint) == "function" then return hint(selectedCharacter or ns.characterKey) end
  if type(hint) == "string" then return optionalText(hint) end
  local help = view.help  -- Tabellen: Erklärung der Ansicht (TableView help)
  if type(help) == "function" then return help(selectedCharacter or ns.characterKey) end
  if type(help) == "string" then return optionalText(help) end
  return nil
end

-- Tooltip eines Hauptreiters: <tab>_TIP, bei einer Ansicht deren Tooltip, sonst die Namen der Unterreiter
function HistoryWindow.EntryTip(entry)
  local text = optionalText(entry.tab .. "_TIP")
  if text then return text end
  if #entry.members == 1 then return HistoryWindow.ViewTip(entry.members[1]) end
  local names = {}
  for i, view in ipairs(entry.members) do names[i] = L[view.tab] end
  return string.format(L.HISTORY_GROUP_CONTAINS, table.concat(names, ", "))
end

-- view.after = Reiter, hinter dem der Unterreiter stehen soll (Module, die später laden als ihr Nachbar); unbekannt = am Ende
local function moveAfter(entry, view)
  if not view.after then return end
  for index, other in ipairs(entry.members) do
    if other.tab == view.after then
      table.remove(entry.members)
      table.insert(entry.members, index + 1, view)
      return
    end
  end
end

-- view = { tab = Locale-Key, group = Locale-Key (optional), hint = Locale-Key oder function(characterKey) (optional),
--          allCharacters = true (optional: gilt für alle Charaktere, die Charakter-Auswahl ist dann aus; UX W18),
--          Create = function(parent, width, height, layout) -> frame mit Render(characterKey, selectionChanged) }
function HistoryWindow.AddView(view)
  view.frame = view.Create(body, HistoryWindow.CONTENT_WIDTH, VIEW_HEIGHT, HistoryWindow.TABLE_LAYOUT)
  view.frame:Hide()

  local entry = view.group and entriesByGroup[view.group]
  if not entry then
    entry = createEntry(view.group or view.tab)
    if view.group then entriesByGroup[view.group] = entry end
  end

  view.subtabButton = Widgets.CreateTab(panel, "GameFontHighlightSmall", function()
    selectView(entry, view)
  end, true)
  Widgets.AttachTooltip(view.subtabButton, function() return L[view.tab] end, function() return HistoryWindow.ViewTip(view) end)

  table.insert(entry.members, view)
  entry.selected = entry.selected or view
  moveAfter(entry, view)
end

---------------------------------------------------------------------------
-- Charakter-Auswahl: Dropdown "Charakter: Name (Level) v" und "..."-Menü (Löschen, Doppel-Eintrag)
---------------------------------------------------------------------------
-- Knopf mit Pfeil rechts im Text; Breite folgt dem Text (setLabel)
local function createDropdownButton(parent, onClick)
  local button = Widgets.CreateButton(parent, CHARACTER_BUTTON_MIN_WIDTH, BUTTON_HEIGHT, onClick)
  local arrow = button:CreateTexture(nil, "OVERLAY")
  arrow:SetTexture(DROPDOWN_ARROW)
  arrow:SetSize(DROPDOWN_ARROW_SIZE, DROPDOWN_ARROW_SIZE)
  arrow:SetPoint("RIGHT", -DROPDOWN_ARROW_INSET, 0)
  button.label:ClearAllPoints()
  button.label:SetPoint("CENTER", -DROPDOWN_ARROW_SIZE / 2, 0)
  function button:SetLabel(text)
    Widgets.SetButtonText(self, text, CHARACTER_BUTTON_MIN_WIDTH)
    self:SetWidth(self:GetWidth() + DROPDOWN_ARROW_SIZE)
  end
  return button
end

local function colored(text, color)
  return string.format("|cff%02x%02x%02x%s|r", math.floor(color[1] * 255 + 0.5), math.floor(color[2] * 255 + 0.5),
    math.floor(color[3] * 255 + 0.5), text)
end

local function characterEntryText(characterKey)
  local character = History.GetCharacter(characterKey)
  local text = string.format(L.HISTORY_CHARACTER, History.DisplayName(characterKey), character.currentLevel.level)
  return colored(text, ns.Theme.ClassColor(character.class, NAME_COLOR))
end

local characterButton
characterButton = createDropdownButton(panel, function()
  if ns.Dropdown.IsOpen() then return ns.Dropdown.Close() end
  local keyEntries = {}
  for index, key in ipairs(History.GetCharacterKeys()) do
    keyEntries[index] = { key = key, text = characterEntryText(key) }
  end
  ns.Dropdown.Open(characterButton, { entries = keyEntries, current = selectedCharacter or ns.characterKey,
    onPick = function(characterKey)
      selectedCharacter = characterKey
      refresh()
    end })
end)
characterButton:SetPoint("LEFT", header.title, "RIGHT", Widgets.SECTION_GAP, 0)  -- im Kopf neben dem Titel
Widgets.AttachTooltip(characterButton, function() return L.HISTORY end, function() return L.HISTORY_CHARACTER_LIST_TIP end)
panel:HookScript("OnHide", function()
  ns.Dropdown.Close()
end)

---------------------------------------------------------------------------
-- "..."-Menü: Daten des gewählten Charakters löschen, aufgehobener Doppel-Eintrag "Name-" zusammenführen oder verwerfen
-- (Tracking/SplitEntry.lua, LT-414); alles mit Rückfrage. Ein Doppel-Eintrag steht als "!" am Menüknopf.
---------------------------------------------------------------------------
local SplitEntry = ns.SplitEntry
local MENU_DELETE, MENU_MERGE, MENU_DISCARD = "delete", "merge", "discard"
local MENU_MARK, MENU_MARK_SPLIT = "...", "...!"  -- Beschriftung des Menüknopfs; "!" = Doppel-Eintrag vorhanden

local confirmDelete = Widgets.ConfirmPopup(ns.PopupKey("DELETE_CHARACTER"), "DELETE_CHARACTER_CONFIRM", function(characterKey)
  ns.DeleteCharacter(characterKey)
  refresh()
end)
local confirmMerge = Widgets.ConfirmPopup(ns.PopupKey("MERGE_SPLIT_ENTRY"), "SPLIT_MERGE_CONFIRM", function(characterKey)
  -- Der Eintrag gibt es noch: abgelehnt, weil das Journal-Archiv nicht geladen werden kann
  if not SplitEntry.Merge(characterKey) and SplitEntry.Find(characterKey) then ns.Print(L.SPLIT_MERGE_NO_ARCHIVE) end
  refresh()
end)
local confirmDiscard = Widgets.ConfirmPopup(ns.PopupKey("DISCARD_SPLIT_ENTRY"), "SPLIT_DISCARD_CONFIRM", function(characterKey)
  SplitEntry.Discard(characterKey)
  refresh()
end)

local function hasSplitEntry()
  return not HistoryWindow.IsAllCharacters() and SplitEntry.Find(selectedCharacter or ns.characterKey) ~= nil
end

local function menuAction(action)
  local characterKey = selectedCharacter or ns.characterKey
  if action == MENU_DELETE then
    confirmDelete(History.DisplayName(characterKey), characterKey)
  elseif action == MENU_MERGE then
    confirmMerge(History.DisplayName(characterKey), characterKey, ns.Format.Duration(SplitEntry.Seconds(SplitEntry.Find(characterKey))))
  elseif action == MENU_DISCARD then
    confirmDiscard(History.DisplayName(characterKey), characterKey)
  end
end

local menuButton
menuButton = Widgets.CreateButton(panel, MENU_BUTTON_WIDTH, BUTTON_HEIGHT, function()
  if ns.Dropdown.IsOpen() then return ns.Dropdown.Close() end
  local menuEntries = { { key = MENU_DELETE, text = L.DELETE_CHARACTER } }
  if hasSplitEntry() then
    table.insert(menuEntries, { key = MENU_MERGE, text = L.SPLIT_MERGE })
    table.insert(menuEntries, { key = MENU_DISCARD, text = L.SPLIT_DISCARD })
  end
  ns.Dropdown.Open(menuButton, { entries = menuEntries, onPick = menuAction })
end)
menuButton:SetPoint("LEFT", characterButton, "RIGHT", MENU_BUTTON_GAP, 0)
-- Export der gewählten Ansicht (Tabelle wie gefiltert) im Kopf links vom Schließen-Knopf
local exportButton = Widgets.CreateButton(panel, EXPORT_BUTTON_WIDTH, BUTTON_HEIGHT, function()
  local frame = selectedEntry.selected.frame
  if frame.ExportView then frame:ExportView() end
end)
exportButton:SetPoint("RIGHT", header.close, "LEFT", -Widgets.HEADER_GAP, 0)
Widgets.AttachTooltip(exportButton, function() return L.EXPORT end, function() return L.EXPORT_TIP end)
Widgets.AttachTooltip(menuButton, function() return L.HISTORY_MENU end, function()
  local text = L.DELETE_CHARACTER_TIP
  if hasSplitEntry() then text = text .. "\n" .. L.SPLIT_MERGE_TIP .. "\n" .. L.SPLIT_DISCARD_TIP end
  return text
end)

-- Ansicht über alle Charaktere: Knopf zeigt "Alle Charaktere", Auswahl und Menü aus (die Auswahl bleibt für die
-- anderen Ansichten erhalten)
local function showCharacterName(characterKey, allCharacters)
  characterButton:SetEnabled(not allCharacters)
  menuButton:SetEnabled(not allCharacters)
  menuButton:SetText(hasSplitEntry() and MENU_MARK_SPLIT or MENU_MARK)
  if allCharacters then
    ns.Dropdown.Close()
    characterButton:SetLabel(L.HISTORY_ALL_CHARACTERS)
    return
  end
  characterButton:SetLabel(string.format(L.HISTORY_CHARACTER_BUTTON, characterEntryText(characterKey)))
end

---------------------------------------------------------------------------
-- Aufbau
---------------------------------------------------------------------------

-- Navigationsliste: Gruppen untereinander, die gewählte klappt auf und zeigt ihre Ansichten eingerückt darunter.
-- Beschriftungen setzen die Breite der Einträge zurück, daher SetSidebar nach jedem SetLabel.
local function layoutNavigation()
  local y = NAV_TOP
  local function place(button, label, indent, active)
    button:SetLabel(label)
    local width = HistoryWindow.NAV_WIDTH - indent
    button:SetSidebar(width)
    button:SetWidth(width)  -- lange Texte (fr/es) werden gekürzt, der Tooltip nennt sie ganz
    button.label:SetWidth(width - Widgets.GROUP_GAP * 2)
    button.label:SetWordWrap(false)
    button:SetActive(active)
    button:ClearAllPoints()
    button:SetPoint("TOPLEFT", panel, "TOPLEFT", MARGIN + indent, y)
    button:Show()
    y = y - NAV_ROW_HEIGHT
  end
  for _, entry in ipairs(entries) do
    local expanded = entry == selectedEntry and #entry.members > 1
    place(entry.tabButton, L[entry.tab], 0, entry == selectedEntry and not expanded)
    for _, view in ipairs(entry.members) do
      if expanded then
        place(view.subtabButton, L[view.tab], NAV_INDENT, view == entry.selected)
      else
        view.subtabButton:SetLabel(L[view.tab])  -- auch versteckte tragen ihren Text (Sprachwechsel, Tests)
        view.subtabButton:Hide()
      end
    end
  end
end

-- Inhalt rechts neben die Navigation
local function placeContent()
  content:ClearAllPoints()
  content:SetPoint("TOPLEFT", MARGIN + HistoryWindow.NAV_WIDTH + Widgets.SECTION_GAP, NAV_TOP)
end

-- Kennzahlen der gewählten Ansicht in die Leiste (leer, wenn die Ansicht keine liefert)
local function showKpis(view)
  kpiBar:SetKpis(view.frame.Kpis and view.frame:Kpis() or {})
end

function refresh()
  if not History.GetCharacter(selectedCharacter or "") then
    selectedCharacter = ns.characterKey
  end

  header:SetTitle(L.HISTORY)
  local selectedView = selectedEntry.selected
  showCharacterName(selectedCharacter, selectedView.allCharacters)

  local selectionChanged = rendered.view ~= selectedView or rendered.character ~= selectedCharacter
  rendered.view, rendered.character = selectedView, selectedCharacter

  for _, entry in ipairs(entries) do
    for _, view in ipairs(entry.members) do
      if view == selectedView then
        view.frame:Render(selectedCharacter, selectionChanged)
        view.frame:Show()
      else
        view.frame:Hide()
      end
    end
  end
  exportButton:SetEnabled(selectedView.frame.ExportView ~= nil)
  Widgets.SetButtonText(exportButton, L.EXPORT, EXPORT_BUTTON_WIDTH)
  showKpis(selectedView)
  layoutNavigation()
  placeContent()
end

-- Für Tests: Gruppeneinträge der Navigation (Buttons) und die obere Kante der Liste
function HistoryWindow.MainTabs()
  local buttons = {}
  for index, entry in ipairs(entries) do buttons[index] = entry.tabButton end
  return buttons
end

-- Für Tests: alle Reiter-Einträge { tab, members = { view, ... }, tabButton }
function HistoryWindow.Entries()
  return entries
end

function HistoryWindow.SubtabsTop()
  return -NAV_TOP
end

-- Ansicht zum Locale-Key zeigen (öffnet das Fenster); false, wenn es sie nicht gibt
function HistoryWindow.ShowView(tabKey)
  local entry, view = findView(tabKey)
  if not entry or not ns.db then return false end
  if not panel:IsShown() then panel:Show() end
  selectView(entry, view)
  return true
end

-- Gilt die gezeigte Ansicht für alle Charaktere (Charakter-Auswahl aus)
-- Gewählter Charakter (Standard: eingeloggter)
function HistoryWindow.SelectedCharacter()
  return selectedCharacter or ns.characterKey
end

function HistoryWindow.IsAllCharacters()
  return selectedEntry ~= nil and selectedEntry.selected.allCharacters == true
end

-- Jede Sekunde nur die gewählte Ansicht (laufende Werte) und den Namen samt Level; Reiter, Texte und Anordnung
-- ändern sich nur bei Klick, Sprach- oder Charakterwechsel und laufen dann über refresh (Roadmap 213)
local function tick()
  if selectedCharacter ~= rendered.character or not History.GetCharacter(selectedCharacter or "") then
    refresh()
    return
  end
  showCharacterName(selectedCharacter, selectedEntry.selected.allCharacters)
  selectedEntry.selected.frame:Render(selectedCharacter, false)
  showKpis(selectedEntry.selected)
end

local sinceUpdate = 0
ns.SetUpdateScript(panel, "HistoryWindow", function(_, elapsed)
  sinceUpdate = sinceUpdate + elapsed
  if sinceUpdate < UPDATE_INTERVAL then return end
  sinceUpdate = 0
  tick()
end)

-- Sprachwechsel bei offenem Fenster
ns.RegisterApply(function()
  if panel:IsShown() then refresh() end
end)

function ns.ToggleHistory()
  if not ns.db then return end
  if panel:IsShown() then
    panel:Hide()
  else
    restoreView()  -- bei jedem Öffnen: folgt auch einem Profilwechsel
    refresh()
    panel:Show()
  end
end
