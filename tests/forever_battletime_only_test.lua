-- Battle Time allein in WoW Forever (ohne Level Time): Anzeige standardmäßig an, Eroberungsbalken mit Teilen,
-- Shift+Tab-Übersicht und Kartenbalken laufen auf dem eigenen Unterbau; jeder Text kommt aus BattleTime/Locales.
local Display = battleTime.BattlegroundDisplay
local Overview = battleTime.BattlegroundOverview
local state = wow.state

-- Fehlende Texte fallen sonst still auf den Schlüssel zurück
local missing = {}
local index = getmetatable(battleTime.L).__index
getmetatable(battleTime.L).__index = function(t, key)
  local text = index(t, key)
  if text == key then missing[key] = true end
  return text
end

local MAP = 1459
C_Map = { GetBestMapForUnit = function() return MAP end }
LE_PARTY_CATEGORY_INSTANCE = 2

expectTrue("Level Time nicht geladen", LevelTimerAPI == nil)
wow.login({ level = 20 })
expect("Anzeige allein standardmäßig an", battleTime.db.bgDisplay, true)

local function tick(seconds)
  wow.advance(seconds or 1)
  wow.update(1)
end

state.areaPois = { [MAP] = {
  { id = 1, name = "Eisblut-Turm", timed = true, seconds = 151, textureIndex = 21 },
  { id = 2, name = "Dun Baldar-Nordbunker", timed = true, seconds = 45, textureIndex = 22 },
} }
state.instance = { name = "Alteractal", type = "pvp" }
state.matchState = 3
state.matchDuration = 65
state.scores = { { name = state.name, faction = 1, classToken = state.class, killingBlows = wow.SECRET,
  deaths = wow.SECRET, damageDone = wow.SECRET, healingDone = wow.SECRET, honorGained = wow.SECRET } }
wow.fire("PLAYER_ENTERING_WORLD")
tick()
expect("Anzeige sichtbar", Display.Shown(), true)
expect("zwei Eroberungsbalken", #Display.Bars(), 2)

state.inGroup = true
local bar = Display.Bars()[1]
bar:GetScript("OnClick")(bar)
expect("Klick teilt eine Zeile", #wow.sentChat, 1)

LevelTimer_BattlegroundOverview("down")
expectTrue("Übersicht sichtbar", Overview.IsShown())
LevelTimer_BattlegroundOverview("up")

-- Eigene Fenster, Minimap-Knopf und /bt (ohne Level Time)
local data = BattleTimeDB.characters[battleTime.characterKey]
data.battlegrounds = {
  { time = 1000, map = "Warsongschlucht", faction = "Horde", result = "win", duration = 600, kb = 4, deaths = 3, hk = 12,
    honor = 412, damage = 86400, healing = 0, marks = 1, rep = 35 },
  { time = 2000, map = "Arathibecken", faction = "Alliance", result = "loss", duration = 900, kb = 1, deaths = 5, hk = 2,
    honor = 100, damage = 1000, healing = 5, marks = 1, rep = 10 },
}
expectTrue("Minimap-Knopf allein", battleTime.MinimapButtonFrame ~= nil)
expect("Minimap-Winkel Standard", battleTime.db.minimap.angle, 225)
expect("Sprache Standard", battleTime.db.language, battleTime.AUTO_LANGUAGE)
local options = battleTime.OptionsWindow.panel
local historyPanel = battleTime.BattlegroundHistoryWindow.Panel()
expectTrue("Fenster zu", not options:IsShown() and not historyPanel:IsShown())

SlashCmdList.BATTLETIME("")
expectTrue("/bt öffnet die Einstellungen", options:IsShown())
-- LT-653: frisch nichts als geändert markiert (Anzeige allein standardmäßig an, auch der Standard fürs Zurücksetzen)
local changedShown = 0
for _, mark in ipairs(battleTime.OptionsWindow.ChangedMarks()) do
  if mark:IsShown() then changedShown = changedShown + 1 end
end
expect("allein: keine Markierung", changedShown, 0)
expect("allein: Standard der Anzeige", battleTime.SettingDefault("bgDisplay"), true)
-- Aufbau der Seite: Verlauf-Knopf oben, dann die Abschnitte Fenster, Karte, Rangliste
local pageEntries = {}
for _, key in ipairs({ "BT_OPEN_HISTORY", "BT_SECTION_WINDOW", "BT_SECTION_MAP", "BT_SECTION_SCOREBOARD" }) do
  local found = battleTime.OptionsWindow.Search(battleTime.L[key])
  expectTrue("Eintrag " .. key, #found > 0)
  pageEntries[key] = found[1]
end
local function top(entry) return entry.y end  -- negativ nach unten: größer = weiter oben
expectTrue("Verlauf-Knopf über Fenster", top(pageEntries.BT_OPEN_HISTORY) > top(pageEntries.BT_SECTION_WINDOW))
expectTrue("Fenster vor Karte vor Rangliste", top(pageEntries.BT_SECTION_WINDOW) > top(pageEntries.BT_SECTION_MAP)
  and top(pageEntries.BT_SECTION_MAP) > top(pageEntries.BT_SECTION_SCOREBOARD))
-- Schalter ändert BattleTimeDB.settings (Eintrag über den Suchindex)
local entries = battleTime.OptionsWindow.Search(battleTime.L.BG_MAP_TIMERS_TOGGLE)
expectTrue("Schalter gefunden", #entries > 0)
entries[1].left:SetChecked(false)
entries[1].left._scripts.OnClick(entries[1].left, "LeftButton")
expect("Schalter schreibt BattleTimeDB", BattleTimeDB.settings.bgMapTimers, false)
battleTime.Set("language", "deDE")
expect("Sprache live", battleTime.L.SETTINGS, "Einstellungen")
battleTime.Set("language", battleTime.AUTO_LANGUAGE)
battleTime.SetMinimapHidden(true)
expect("Minimap-Knopf ausgeblendet", battleTime.MinimapButtonFrame:IsShown(), false)
battleTime.SetMinimapHidden(false)
expect("Minimap-Knopf eingeblendet", battleTime.MinimapButtonFrame:IsShown(), true)
options:Hide()

SlashCmdList.BATTLETIME("history")
expectTrue("/bt history öffnet den Verlauf", historyPanel:IsShown())
local matches = wow.shownTable()
expect("Partien in der Tabelle", #matches:GetVisibleRecords(), 2)
local detail = battleTime.BattlegroundHistoryWindow.Detail()
expectTrue("Detail zu", not detail:IsShown())
-- Kacheln: Summaries nur bei geänderter Partienzahl neu berechnen, nicht jede Sekunde
local BGHistory = battleTime.BattlegroundHistory
local realSummaries, summaryCalls = BGHistory.Summaries, { 0 }
BGHistory.Summaries = function(...) summaryCalls[1] = summaryCalls[1] + 1; return realSummaries(...) end
battleTime.ShowHistory()
local afterOpen = summaryCalls[1]
expectTrue("Öffnen berechnet", afterOpen > 0)
wow.advance(3) wow.update(3) wow.advance(3) wow.update(3)
expect("Kacheln ohne neue Partie nicht neu berechnet", summaryCalls[1], afterOpen)
table.insert(BGHistory.GetAll(), { time = 3000, map = "Alteractal", result = "win" })
wow.advance(3) wow.update(3)
expectTrue("neue Partie berechnet neu", summaryCalls[1] > afterOpen)
table.remove(BGHistory.GetAll())
BGHistory.Summaries = realSummaries
local row = wow.findFrame(function(frame) return rawget(frame, "cells") ~= nil and frame._scripts.OnMouseUp ~= nil and frame:IsShown()
end)
row._scripts.OnMouseUp(row, "LeftButton")
expectTrue("Klick zeigt die Details", detail:IsShown())
expect("Zurück-Knopf 28 px (DESIGN.md)", detail.backButton:GetHeight(), 28)
wow.click(battleTime.L.BT_BACK)
expectTrue("Zurück schließt die Details", not detail:IsShown())
wow.click(battleTime.L.HISTORY_TAB_BG_SUMMARY)
expect("Bilanz je Schlachtfeld", #wow.shownTable():GetVisibleRecords(), 2)
wow.click(battleTime.L.HISTORY_TAB_BATTLEGROUNDS)
wow.click(battleTime.L.HISTORY_BG_CLEAR)  -- Rückfrage, erst nach Bestätigung wird gelöscht (LT-648)
expect("Rückfrage zeigt den Charakter", wow.popup.name, "BATTLETIME_CLEAR_HISTORY")
expect("noch nicht gelöscht", #battleTime.BattlegroundHistory.GetAll(), 2)
StaticPopupDialogs[wow.popup.name].OnAccept(nil, wow.popup.data)
expect("Verlauf geleert", #battleTime.BattlegroundHistory.GetAll(), 0)
historyPanel:Hide()

SlashCmdList.BATTLETIME("edit")
expectTrue("/bt edit schaltet den Edit-Modus ein", battleTime.EditMode.IsActive())
SlashCmdList.BATTLETIME("edit")
expectTrue("/bt edit beendet ihn", not battleTime.EditMode.IsActive())
SlashCmdList.BATTLETIME("help")

tick(3)
-- Schnellmenü (LT-627) mit dem eigenen Unterbau: Rechtsklick öffnet es, Ausblenden/Einstellungen stehen darin
local frame = battleTime.Frames.Get("battleground").frame
frame._scripts.OnMouseUp(frame, "RightButton")
local menuState = battleTime.QuickMenu.State()
expectTrue("allein: Schnellmenü offen", menuState.open)
expect("allein: Einträge", #menuState.entries, 7)
menuState.entries[7].row._scripts.OnClick(menuState.entries[7].row)
expectTrue("allein: Einstellungen offen", BattleTimeOptions:IsShown())
-- /bt edit allein: eigener Edit-Modus mit den Anzeigen von Battle Time, Sperre unter "locked" der eigenen Datenbank
SlashCmdList.BATTLETIME("edit")
expectTrue("/bt edit allein", battleTime.EditMode.IsActive() and battleTime.EditMode.Overlay("battleground"):IsShown())
battleTime.EditMode.Leave()
expect("Sperre in BattleTimeDB", battleTime.LOCK_SETTING, "locked")
battleTime.Set("locked", true)
expect("gesperrt: nicht ziehbar", battleTime.Frames.CanDrag(battleTime.Frames.Get("battleground")), false)
battleTime.Set("locked", false)

local keys = {}
for key in pairs(missing) do table.insert(keys, key) end
table.sort(keys)
expect("keine fehlenden Texte", table.concat(keys, ", "), "")
expect("keine Lua-Fehler", #wow.errors, 0)
