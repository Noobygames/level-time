-- Optionen: Schlachtfeld-Abschnitt auf der Seite Zeit-Anzeigen (Anzeige, Kartenzeiten, Rangliste) für das Addon
-- Battle Time. Es lädt nach Level Time (die Seiten stehen beim Laden schon), daher hier und nur, wenn es laden wird;
-- die Einstellungen liegen dann in LevelTimerDB.
local _, ns = ...
local loadable = C_AddOns and C_AddOns.IsAddOnLoadable and C_AddOns.IsAddOnLoadable("BattleTime")
if not loadable then return end
local O = ns.OptionsCore
local addSection, addToggles, addFrameScaleSlider = O.addSection, O.addToggles, O.addFrameScaleSlider
local toggle, dependent = O.toggle, O.dependent

O.extendPage("OPTIONS_TAB_TIME_DISPLAYS", function()
  -- Schlachtfeld-Anzeige: Warteschlange, Spielstand und Zeiten der Ziele
  addSection("SECTION_BATTLEGROUND")
  addToggles({
    toggle("BG_DISPLAY_TOGGLE", "bgDisplay"),
    dependent(toggle("BG_QUEUE_TOGGLE", "bgDisplayQueue"), "bgDisplay"),
    dependent(toggle("BG_READY_SOUND_TOGGLE", "bgReadySound"), "bgDisplay"),
    dependent(toggle("BG_OBJECTIVES_TOGGLE", "bgDisplayObjectives"), "bgDisplay"),
    dependent(toggle("BG_MARKS_TOGGLE", "bgDisplayMarks"), "bgDisplay"),
  })
  addFrameScaleSlider("BG_SCALE", "battleground", nil, true)
  addToggles({ toggle("BG_MAP_TIMERS_TOGGLE", "bgMapTimers") })
  -- Rangliste per gehaltener Taste (nicht in Classic Era, dort fehlt die Schnittstelle)
  if ns.Client.HasBattlegroundScores() then
    addToggles({
      toggle("BG_OVERVIEW_TOGGLE", "bgOverview"),
      dependent(toggle("BG_OVERVIEW_TAB_TOGGLE", "bgOverviewTab"), "bgOverview"),
    })
  end
end)
