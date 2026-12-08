-- Optionen, Reiter Battle Time (nach Zeit-Anzeigen): Verlauf-Knopf, dann die Abschnitte Fenster, Karte und Rangliste des Addons
-- Battle Time. Es lädt nach Level Time (die Seiten stehen beim Laden schon), daher hier und nur, wenn es laden wird;
-- die Einstellungen liegen dann in LevelTimerDB.
local _, ns = ...
local loadable = C_AddOns and C_AddOns.IsAddOnLoadable and C_AddOns.IsAddOnLoadable("BattleTime")
if not loadable then return end
local O = ns.OptionsCore
local addPage, finishPage = O.addPage, O.finishPage
local addSection, addToggles, addFrameScaleSlider = O.addSection, O.addToggles, O.addFrameScaleSlider
local toggle, dependent = O.toggle, O.dependent

local HISTORY_VIEW = "HISTORY_TAB_BATTLEGROUNDS"  -- Schlachtfeld-Tabellen im Verlauf (von Battle Time angemeldet)

addPage("OPTIONS_TAB_BATTLETIME")
-- Verlauf ganz oben: der häufigste Weg von hier
O.addButton("BT_OPEN_HISTORY", function() ns.HistoryWindow.ShowView(HISTORY_VIEW) end)
-- Fenster: Warteschlange, Spielstand und Zeiten der Ziele
addSection("BT_SECTION_WINDOW")
addToggles({
  toggle("BG_DISPLAY_TOGGLE", "bgDisplay"),
  dependent(toggle("BG_QUEUE_TOGGLE", "bgDisplayQueue"), "bgDisplay"),
  dependent(toggle("BG_READY_SOUND_TOGGLE", "bgReadySound"), "bgDisplay"),
  dependent(toggle("BG_OBJECTIVES_TOGGLE", "bgDisplayObjectives"), "bgDisplay"),
  dependent(toggle("BG_MARKS_TOGGLE", "bgDisplayMarks"), "bgDisplay"),
})
O.addButton("BT_PREVIEW", function() if ns.CycleBattlegroundPreview then ns.CycleBattlegroundPreview() end end)
addFrameScaleSlider("BG_SCALE", "battleground", nil, true)
-- Karte: Eroberungszeiten auf Welt- und Schlachtfeldkarte
addSection("BT_SECTION_MAP")
addToggles({ toggle("BG_MAP_TIMERS_TOGGLE", "bgMapTimers") })
-- Rangliste per gehaltener Taste (nicht in Classic Era, dort fehlt die Schnittstelle)
if ns.Client.HasBattlegroundScores() then
  addSection("BT_SECTION_SCOREBOARD")
  addToggles({
    toggle("BG_OVERVIEW_TOGGLE", "bgOverview"),
    dependent(toggle("BG_OVERVIEW_TAB_TOGGLE", "bgOverviewTab"), "bgOverview"),
  })
end
-- Warteschlangen von Gilde und Freunden (BattleTime/Assist/BattlegroundGroupQueue.lua)
addSection("SECTION_BG_GROUP_QUEUE")
addToggles({
  dependent(toggle("BG_SHOW_GROUP_QUEUE_TOGGLE", "bgShowGroupQueue"), "bgDisplay"),
  toggle("BG_SHARE_QUEUE_GUILD_TOGGLE", "bgShareQueueGuild"),
  toggle("BG_SHARE_QUEUE_FRIENDS_TOGGLE", "bgShareQueueFriends"),
})
finishPage()
