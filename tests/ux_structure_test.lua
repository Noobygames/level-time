-- UX-Review Paket 4 (Struktur): Historie in sieben Hauptreitern (W13) mit alten historyTab-Werten, Charakter-Dropdown
-- aus bei Ansichten über alle Charaktere (W18), je eine Tabelle mit Spalten-Vorlagen (W21, LT-586), Bereich in
-- den Layouts ohne Reiter (W7), Titel der Split-Liste mit dem Vergleich (W25) und die neuen Orte in den Einstellungen
-- (S11, S15, S16, S18, S20).
local L = addon.L
local Stats = addon.Stats
local HistoryWindow = addon.HistoryWindow
wow.login({ level = 12, xp = 0, xpMax = 1000 })

---------------------------------------------------------------------------
-- W13: Hauptreiter in fester Reihenfolge, jede Ansicht erreichbar
---------------------------------------------------------------------------
SlashCmdList.LEVELTIMER("history")
local tabs = {}
for index, entry in ipairs(HistoryWindow.Entries()) do tabs[index] = entry.tab end
expect("Hauptreiter", table.concat(tabs, ","), table.concat(HistoryWindow.TAB_ORDER, ","))
expect("sieben Hauptreiter", #HistoryWindow.Entries(), 7)
expect("Reiterzeile in derselben Reihenfolge", HistoryWindow.MainTabs()[4], HistoryWindow.Entries()[4].tabButton)

local function groupOf(viewKey)
  for _, entry in ipairs(HistoryWindow.Entries()) do
    for _, view in ipairs(entry.members) do
      if view.tab == viewKey then return entry.tab end
    end
  end
end
for viewKey, group in pairs({
  HISTORY_TAB_LEVELS = "HISTORY_GROUP_LEVELS", HISTORY_TAB_TIMELINE = "HISTORY_GROUP_LEVELS",
  HISTORY_TAB_SESSIONS = "HISTORY_GROUP_SESSIONS",
  HISTORY_TAB_KILLS = "HISTORY_GROUP_JOURNAL", HISTORY_TAB_INSTANCES = "HISTORY_GROUP_JOURNAL",
  HISTORY_TAB_ZONES = "HISTORY_GROUP_ANALYSIS", HISTORY_TAB_REPUTATION = "HISTORY_GROUP_ANALYSIS",
  HISTORY_TAB_MONEY = "HISTORY_GROUP_ANALYSIS", HISTORY_TAB_TURN_IN = "HISTORY_GROUP_ANALYSIS",
  HISTORY_TAB_QUEST_EFFICIENCY = "HISTORY_GROUP_ANALYSIS", HISTORY_TAB_RUNS = "HISTORY_GROUP_SPEEDRUN",
  HISTORY_TAB_RECORDS = "HISTORY_GROUP_SPEEDRUN", HISTORY_TAB_PERSONAL_RECORDS = "HISTORY_GROUP_SPEEDRUN",
  HISTORY_TAB_WORLD_RECORDS = "HISTORY_GROUP_SPEEDRUN", HISTORY_TAB_QUEST_SPLITS = "HISTORY_GROUP_SPEEDRUN",
  HISTORY_TAB_CHARACTERS = "HISTORY_TAB_CHARACTERS", CHART_PROGRESS = "HISTORY_TAB_CHARTS",
}) do
  expect("Ansicht " .. viewKey, groupOf(viewKey), group)
end
for _, entry in ipairs(HistoryWindow.Entries()) do
  for _, view in ipairs(entry.members) do
    expectTrue("zeigbar: " .. view.tab, HistoryWindow.ShowView(view.tab))
    expect("gemerkt: " .. view.tab, LevelTimerDB.historyTab, view.tab)
  end
end
expect("unbekannte Ansicht", HistoryWindow.ShowView("GIBT_ES_NICHT"), false)

-- Gespeicherte Werte von vorher (Ansicht-Keys blieben gleich) öffnen ihre Ansicht im neuen Reiter
local function reopenWith(historyTab)
  LevelTimerDB.historyTab = historyTab
  if LevelTimerHistory:IsShown() then SlashCmdList.LEVELTIMER("history") end
  SlashCmdList.LEVELTIMER("history")
  return wow.shownTable()
end
reopenWith("HISTORY_TAB_PERSONAL_RECORDS")
expect("Persönliche Rekorde unter Speedrun & Rekorde", HistoryWindow.Entries()[6].selected.tab,
  "HISTORY_TAB_PERSONAL_RECORDS")
expectTrue("Reiter aktiv", HistoryWindow.Entries()[6].tabButton.label._text == L.HISTORY_GROUP_SPEEDRUN)
reopenWith("HISTORY_TAB_ZONES")
expect("Zonen unter Auswertung", HistoryWindow.Entries()[4].selected.tab, "HISTORY_TAB_ZONES")
-- Alte Ansichten, die in anderen aufgegangen sind (LT-586)
reopenWith("HISTORY_TAB_LEVEL_KILLS")
expect("Kills & Items (Level) -> Level-Tabelle", HistoryWindow.Entries()[1].selected.tab, "HISTORY_TAB_LEVELS")
reopenWith("HISTORY_TAB_SESSION_KILLS")
expect("Kills & Items (Sessions) -> Sessions-Tabelle", HistoryWindow.Entries()[2].selected.tab, "HISTORY_TAB_SESSIONS")
reopenWith("HISTORY_TAB_COMPARE")
expect("Vergleich -> Charaktere", HistoryWindow.Entries()[7].selected.tab, "HISTORY_TAB_CHARACTERS")
reopenWith("HISTORY_TAB_KAPUTT")
expectTrue("unbekannter Wert: erster Reiter", wow.shownTable() ~= nil)

---------------------------------------------------------------------------
-- W21 (LT-586): je eine Tabelle für Level und Sessions mit allen Spalten; Vorlagen (Chips) wählen die sichtbaren
---------------------------------------------------------------------------
local function csvHeader(viewKey)
  HistoryWindow.ShowView(viewKey)
  local cells, text = {}, wow.shownTable():BuildCsv():match("^[^\n]*")
  for cell in (text .. L.CSV_SEPARATOR):gmatch("(.-)" .. L.CSV_SEPARATOR:gsub("%p", "%%%0")) do cells[#cells + 1] = cell end
  return cells
end
local function columnIndex(header, headerKey)
  for index, cell in ipairs(header) do
    if cell == L[headerKey] then return index end
  end
end
local function expectShown(viewKey, headerKey, shown)
  local index = columnIndex(csvHeader(viewKey), headerKey)
  expectTrue(viewKey .. " hat die Spalte " .. headerKey, index ~= nil)
  expect(viewKey .. ": " .. headerKey .. (shown and " sichtbar" or " verborgen"), wow.shownTable():IsColumnShown(index), shown)
end
for _, viewKey in ipairs({ "HISTORY_TAB_LEVELS", "HISTORY_TAB_SESSIONS" }) do
  expectShown(viewKey, "HISTORY_XP_RATE", true)   -- Kern
  expectShown(viewKey, "HISTORY_GOLD", true)
  expectShown(viewKey, "HISTORY_KILL_RATE", false)
  expectShown(viewKey, "HISTORY_PVP", false)
  expectTrue(viewKey .. ": CSV enthält auch verborgene Spalten", columnIndex(csvHeader(viewKey), "HISTORY_ITEM_RATE") ~= nil)
end
expect("keine zweite Tabelle für Kills & Items", HistoryWindow.Entries()[2].members[2], nil)

-- Vorlage "Kills & Items" (Sessions: zuletzt angelegter Chip dieses Namens): Kills/h sichtbar, XP/h verborgen
expectTrue("Chip Kills & Items (Sessions)", wow.click(L.HISTORY_PRESET_KILLS, true))
expectShown("HISTORY_TAB_SESSIONS", "HISTORY_KILL_RATE", true)
expectShown("HISTORY_TAB_SESSIONS", "HISTORY_XP_RATE", false)
expectTrue("Chip Kern (Sessions)", wow.click(L.HISTORY_PRESET_CORE, true))
expectShown("HISTORY_TAB_SESSIONS", "HISTORY_XP_RATE", true)
expectShown("HISTORY_TAB_SESSIONS", "HISTORY_KILL_RATE", false)
-- Level: Zeitaufteilung und XP-Quellen sind Vorlagen derselben Tabelle
HistoryWindow.ShowView("HISTORY_TAB_LEVELS")
expectTrue("Chip Zeitaufteilung (Level)", wow.click(L.HISTORY_PRESET_TIME))
expectShown("HISTORY_TAB_LEVELS", "HISTORY_COMBAT", true)
expectShown("HISTORY_TAB_LEVELS", "HISTORY_GOLD", false)
expectTrue("Chip XP-Quellen (Level)", wow.click(L.HISTORY_PRESET_XP))
expectShown("HISTORY_TAB_LEVELS", "HISTORY_XP_KILLS", true)
expectShown("HISTORY_TAB_LEVELS", "HISTORY_COMBAT", false)
expectTrue("Chip Kern (Level)", wow.click(L.HISTORY_PRESET_CORE))
expectShown("HISTORY_TAB_LEVELS", "HISTORY_GOLD", true)

-- Charaktere: Twink-Vorlage zeigt Erholt, die Vergleichs-Vorlage Tode; Instanzen: Kills, Tode, Bosse im Standard
expectShown("HISTORY_TAB_CHARACTERS", "HISTORY_RESTED", true)
expectShown("HISTORY_TAB_CHARACTERS", "HISTORY_DEATHS", false)
expectTrue("Chip Vergleich", wow.click(L.HISTORY_PRESET_COMPARE))
expectShown("HISTORY_TAB_CHARACTERS", "HISTORY_DEATHS", true)
expectShown("HISTORY_TAB_CHARACTERS", "HISTORY_LAST_SEEN", false)
for _, headerKey in ipairs({ "HISTORY_KILLS", "HISTORY_DEATHS", "HISTORY_BOSSES" }) do
  expectShown("HISTORY_TAB_INSTANCES", headerKey, true)
end
expectShown("HISTORY_TAB_INSTANCES", "HISTORY_INSTANCE_SIZE", false)

-- Gespeicherte Spaltenwahl der Spieler gilt weiter
addon.db.tableColumns.HISTORY_TAB_INSTANCES = { HISTORY_KILLS = false }
HistoryWindow.ShowView("HISTORY_TAB_LEVELS")
expectShown("HISTORY_TAB_INSTANCES", "HISTORY_KILLS", false)
expectShown("HISTORY_TAB_INSTANCES", "HISTORY_DEATHS", true)
addon.db.tableColumns.HISTORY_TAB_INSTANCES = nil

---------------------------------------------------------------------------
-- W18: Ansichten über alle Charaktere schalten die Auswahl aus
---------------------------------------------------------------------------
local function findButton(text, exact)
  return wow.findFrame(function(frame)
    local label = rawget(frame, "label")
    local matches = label and label._text and (label._text == text or (not exact and label._text:find(text, 1, true)))
    return matches and rawget(frame, "_scripts") and frame._scripts.OnClick ~= nil
  end)
end
local characterLine = string.format(L.HISTORY_CHARACTER, addon.History.DisplayName(addon.characterKey), 12)
HistoryWindow.ShowView("HISTORY_TAB_LEVELS")
local characterButton = findButton(characterLine)
local menuButton = findButton("...", true)
expectTrue("Charakter-Dropdown und Menü da", characterButton ~= nil and menuButton ~= nil)
for _, viewKey in ipairs({ "HISTORY_TAB_CHARACTERS", "HISTORY_TAB_PERSONAL_RECORDS", "HISTORY_TAB_RUNS",
  "HISTORY_TAB_RECORDS", "HISTORY_TAB_WORLD_RECORDS", "HISTORY_TAB_QUEST_EFFICIENCY" }) do
  HistoryWindow.ShowView(viewKey)
  expectTrue(viewKey .. ": alle Charaktere", HistoryWindow.IsAllCharacters())
  expectTrue(viewKey .. ": Name ersetzt", characterButton.label._text:find(L.HISTORY_ALL_CHARACTERS, 1, true) ~= nil)
  expect(viewKey .. ": Auswahl aus", characterButton:IsEnabled(), false)
  expect(viewKey .. ": Menü aus", menuButton:IsEnabled(), false)
end
HistoryWindow.ShowView("HISTORY_TAB_LEVELS")
expect("eigene Ansicht: Auswahl an", HistoryWindow.IsAllCharacters(), false)
expectTrue("Name wieder da", characterButton.label._text:find(characterLine, 1, true) ~= nil)
expect("Auswahl wieder an", characterButton:IsEnabled(), true)
expect("Menü wieder an", menuButton:IsEnabled(), true)
wow.update(1.1)  -- Takt bleibt bei der Auswahl
expect("Takt: Auswahl an", characterButton:IsEnabled(), true)

-- Charakter-Dropdown: alle gespeicherten Charaktere, Menü: Löschen (mit Doppel-Eintrag auch Zusammenführen/Verwerfen)
characterButton._scripts.OnClick(characterButton, "LeftButton")
expectTrue("Dropdown offen", addon.Dropdown.IsOpen())
expect("ein Charakter in der Liste", #addon.Dropdown.State().rows, #addon.History.GetCharacterKeys())
addon.Dropdown.Close()
menuButton._scripts.OnClick(menuButton, "LeftButton")
expect("Menü ohne Doppel-Eintrag: nur Löschen", #addon.Dropdown.State().rows, 1)
expect("Menü: Löschen", addon.Dropdown.State().rows[1].text, L.DELETE_CHARACTER)
addon.Dropdown.Close()
expect("Menüknopf ohne Hinweis", menuButton.label._text, "...")
LevelTimerStatsDB.splitCharacters = { [addon.character.guid] = { name = "Doppel" } }
wow.update(1.1)
expect("Menüknopf mit Ausrufezeichen bei Doppel-Eintrag", menuButton.label._text, "...!")
menuButton._scripts.OnClick(menuButton, "LeftButton")
expect("Menü mit Doppel-Eintrag: drei Einträge", #addon.Dropdown.State().rows, 3)
addon.Dropdown.Close()
LevelTimerStatsDB.splitCharacters = nil
SlashCmdList.LEVELTIMER("history")

---------------------------------------------------------------------------
-- W7: Kompakt, Text und Uhr zeigen den Bereich
---------------------------------------------------------------------------
local elements = addon.TimerWindow.Elements()
local function showLayout(id, scope)
  addon.Set("windowLayout", id)
  addon.Set("windowScope", scope or Stats.LEVEL)
  wow.update(1)
end
local levelText = string.format(L.TAB_LEVEL, 12)
showLayout("compact")
expect("kompakt: Bereich sichtbar", elements.sub:IsShown(), true)
expect("kompakt: Level", elements.sub._text, levelText)
showLayout("compact", Stats.SESSION)
expect("kompakt: Session", elements.sub._text, L.TAB_SESSION)
addon.Set("textLabels", true)
showLayout("text")
expect("Text: Bereich mit Bezeichnungen", elements.sub._text, levelText)
addon.Set("textLabels", false)
wow.update(1)
expect("Text ohne Bezeichnungen: nur die Zahl", elements.sub:IsShown(), false)
addon.Set("textLabels", true)
addon.Set("bigTime", true)
showLayout("compact")
expect("Große Zeit: Bereich vorn", elements.sub._text, levelText)
expect("Große Zeit: Zeit groß", elements.big:IsShown(), true)
addon.Set("bigTime", false)
showLayout("table")
expect("Tabelle: Reiter statt Bereichszeile", elements.sub:IsShown(), false)

---------------------------------------------------------------------------
-- W25: Split-Liste nennt den Vergleich
---------------------------------------------------------------------------
local SplitList = addon.SplitList
addon.Set("splitComparison", addon.Splits.BEST)
expect("gegen Bestzeit", SplitList.TitleText(), string.format(L.SPLIT_LIST_TITLE_VS, L.SPLIT_LIST_TITLE, L.SPLIT_VS_BEST))
addon.Set("splitComparison", addon.Splits.PERSONAL_BEST)
expect("gegen PB", SplitList.TitleText(), string.format(L.SPLIT_LIST_TITLE_VS, L.SPLIT_LIST_TITLE, L.SPLIT_VS_PB))
addon.Set("splitReference", { id = "Fremd-Realm", name = "Schnellerläufer", times = { [1] = 60 } })
addon.Set("splitComparison", addon.Splits.RUN)
expect("gegen gewählten Lauf", SplitList.TitleText(),
  string.format(L.SPLIT_LIST_TITLE_VS, L.SPLIT_LIST_TITLE, "Schnellerläufer"))
addon.Set("showSplitList", true)
wow.update(1)
expect("Titel in der Liste", wow.findFrame(function(frame)
  return rawget(frame, "_text") == SplitList.TitleText()
end) ~= nil, true)

---------------------------------------------------------------------------
-- S11/S18: Level-Up-Seite und Stream-Abkürzungen
---------------------------------------------------------------------------
local options = addon.OptionsWindow
addon.Set("optionsAdvanced", true)
SlashCmdList.LEVELTIMER("config")
local function entryOf(labelKey)
  for _, entry in ipairs(options.Search(L[labelKey])) do
    if not entry.isPage and entry.tipKey == labelKey .. "_TIP" then return entry end
  end
end
options.ShowPage("OPTIONS_PAGE_LEVEL_UP")
local banner = entryOf("ALERT_TOGGLE_LEVEL_UP")
addon.Set("levelUpWindow", true)
options.Refresh(addon.db)
expect("Einblendung ausgegraut mit Level-Up-Fenster", banner.left:GetAlpha() < 1, true)
addon.Set("levelUpWindow", false)
options.Refresh(addon.db)
expect("Einblendung ohne Fenster an", banner.left:GetAlpha(), 1)

options.ShowPage("OPTIONS_TAB_STREAM")
local streamLayout = entryOf("STREAM_LAYOUT")
expect("Stream: Layout-Abkürzung", streamLayout and streamLayout.sub.key, "OPTIONS_TAB_STREAM")
expectTrue("sichtbar", streamLayout.left:IsVisible())
local outlinePages = {}
for _, entry in ipairs(options.Search(L.THEME_OUTLINE)) do
  if entry.tipKey == "THEME_OUTLINE_TIP" then outlinePages[entry.sub.key] = true end
end
expectTrue("Kontur unter Aussehen", outlinePages.OPTIONS_PAGE_LOOK)
expectTrue("Kontur auch unter Stream", outlinePages.OPTIONS_TAB_STREAM)
LevelTimerOptions:Hide()
expect("keine Fehler", #wow.errors, 0)
