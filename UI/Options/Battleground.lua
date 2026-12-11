-- Optionen, Reiter Battle Time (nach Zeit-Anzeigen): Verlauf-Knopf, dann die Abschnitte Fenster, Karte, Rangliste und Je Schlachtfeld
-- des Addons Battle Time. Es lädt nach Level Time (die Seiten stehen beim Laden schon), daher hier und nur, wenn es laden wird;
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
  dependent(toggle("BG_BAR_READY_TOGGLE", "bgBarReady"), "bgDisplay"),
  dependent(toggle("BG_BAR_SPIRIT_TOGGLE", "bgBarSpirit"), "bgDisplay"),
  dependent(toggle("BG_BAR_START_TOGGLE", "bgBarStart"), "bgDisplay"),
  dependent(toggle("BG_HIDE_GAME_START_TOGGLE", "bgHideGameStart"), "bgBarStart"),
  dependent(toggle("BG_BAR_FLAG_RETURN_TOGGLE", "bgBarFlagReturn"), "bgDisplay"),
  dependent(toggle("BG_OBJECTIVES_TOGGLE", "bgDisplayObjectives"), "bgDisplay"),
  dependent(toggle("BG_SCORE_TOGGLE", "bgDisplayScore"), "bgDisplay"),
  dependent(toggle("BG_FORECAST_TOGGLE", "bgDisplayForecast"), "bgDisplay"),
  dependent(toggle("BG_BOSSES_TOGGLE", "bgDisplayBosses"), "bgDisplay", "bgDisplayMap"),
  dependent(toggle("BG_CARRIERS_TOGGLE", "bgDisplayCarriers"), "bgDisplay", "bgDisplayMap"),
  dependent(toggle("BG_MARKS_TOGGLE", "bgDisplayMarks"), "bgDisplay"),
  toggle("BT_LOCK_FRAME", "battleTimeLocked"),  -- eigene Sperre, unabhängig von der von Level Time
})
-- Jeder Klick zeigt das nächste Schlachtfeld; endet beim Seitenwechsel und Schließen (Haken von Battle Time, ältere
-- Versionen ohne Stopp-Haken laufen weiter wie bisher)
O.builder.AddPreviewButton("BT_PREVIEW", {
  next = function() if ns.CycleBattlegroundPreview then ns.CycleBattlegroundPreview() end end,
  stop = function() if ns.StopBattlegroundPreview then ns.StopBattlegroundPreview() end end,
  active = function() return ns.BattlegroundPreviewKey ~= nil and ns.BattlegroundPreviewKey() ~= nil end,
  label = function() return ns.BattlegroundPreviewButtonText and ns.BattlegroundPreviewButtonText() end,
})
addFrameScaleSlider("BG_SCALE", "battleground", nil, true)
-- Nur die Anzeigen von Battle Time verschieben (Besitzer BattleTimeAPI.EDIT_OWNER, Lib/Frames.lua)
O.addButton("BT_EDIT_LAYOUT", function()
  O.builder.panel:Hide()  -- Platz für die Anzeigen
  ns.EditMode.Enter(BattleTimeAPI and BattleTimeAPI.EDIT_OWNER)
end)
-- Karte: Eroberungszeiten auf Welt- und Schlachtfeldkarte
addSection("BT_SECTION_MAP")
addToggles({
  toggle("BG_MAP_TIMERS_TOGGLE", "bgMapTimers"),
  toggle("BG_MAP_HUD_TOGGLE", "bgDisplayMap"),
  toggle("BG_ALARM_TOGGLE", "bgAlarm"),
  dependent(toggle("BG_ALARM_SOUND_TOGGLE", "bgAlarmSound"), "bgAlarm"),
})
-- Rangliste per gehaltener Taste (nicht in Classic Era, dort fehlt die Schnittstelle)
if ns.Client.HasBattlegroundScores() then
  addSection("BT_SECTION_SCOREBOARD")
  addToggles({
    toggle("BG_OVERVIEW_TOGGLE", "bgOverview"),
    dependent(toggle("BG_OVERVIEW_TAB_TOGGLE", "bgOverviewTab"), "bgOverview"),
  })
end
-- Warteschlangen von Gilde und Freunden (BattleTime/Assist/BattlegroundGroupQueue.lua)
-- Gilden-Teilen ohne Gilde gesperrt; der Tooltip sagt warum (LT-645)
local function guildOnly(definition)
  definition.enabled = function()
    local inGuild = IsInGuild()
    return not ns.IsSecret(inGuild) and inGuild and true or false
  end
  definition.disabledTip = "BG_SHARE_QUEUE_NO_GUILD"
  return definition
end
addSection("SECTION_BG_GROUP_QUEUE")
addToggles({
  dependent(toggle("BG_SHOW_GROUP_QUEUE_TOGGLE", "bgShowGroupQueue"), "bgDisplay"),
  guildOnly(toggle("BG_SHARE_QUEUE_GUILD_TOGGLE", "bgShareQueueGuild")),
  toggle("BG_SHARE_QUEUE_FRIENDS_TOGGLE", "bgShareQueueFriends"),
  dependent(toggle("BG_GROUP_QUEUE_SOUND_TOGGLE", "bgGroupQueueSound"), "bgShowGroupQueue"),
  dependent(toggle("BG_GROUP_QUEUE_ONLY_MINE_TOGGLE", "bgGroupQueueOnlyMine"), "bgShowGroupQueue"),
  dependent(toggle("BG_GROUP_QUEUE_WINDOW_TOGGLE", "bgGroupQueueWindow"), "bgShowGroupQueue"),
})
-- Je Schlachtfeld eigene Werte für einen Teil der Fenster-Einstellungen (Lib/BattlegroundSettings.lua)
ns.BattlegroundSettings.AddOptions(O.builder)
finishPage()
