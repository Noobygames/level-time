-- Optionen, Reiter Zeit-Anzeigen: Lagerfeuer, Essen und Schlafsack (Lib/TimerDisplay.lua) sowie Reisen (Flugzeiten,
-- Schiffe und Zeppeline). Das sind Anzeigen mit Zähler; die Erinnerungen dazu stehen unter Hinweise & Warnungen.
local _, ns = ...
local O = ns.OptionsCore
local L = ns.L
local addPage, finishPage, addSection, addSlider = O.addPage, O.finishPage, O.addSection, O.addSlider
local addToggles, addHint, addSubPage = O.addToggles, O.addHint, O.addSubPage
local finishSubPages, toggle, dependent, advanced = O.finishSubPages, O.toggle, O.dependent, O.advanced
local addFrameScaleSlider = O.addFrameScaleSlider

-- Zeit-Anzeigen (Lib/TimerDisplay.lua): Größe und Vorschau; Texte <PREFIX>_SCALE, _PREVIEW. Verschieben und
-- Zurücksetzen übernimmt der Edit-Modus (Button unten)
local function addTimerDisplayControls(prefix, display, frameId)
  addFrameScaleSlider(prefix .. "_SCALE", frameId, nil, true)
  -- Jeder Klick zeigt den nächsten Zustand (Hinweis, Countdown, fertig); endet nach Ablauf, Seitenwechsel oder Schließen
  O.builder.AddPreviewButton(prefix .. "_PREVIEW", {
    next = function() display.Preview() end,
    stop = function() display.StopPreview() end,
    active = function() return display.IsPreviewing() end,
  })
end

addPage("OPTIONS_TAB_TIME_DISPLAYS")
-- Lager, Essen, Schlafsack: nur Clients mit dem jeweiligen System (sonst bliebe die Seite leer)
if ns.CampFire.IsAvailable() or ns.FoodTimer.IsAvailable() or ns.SleepTimer.IsAvailable() then
  addSubPage("COMFORT_PAGE_TIMERS")
end
if ns.CampFire.IsAvailable() then
  addSection("SECTION_CAMP")
  addToggles({
    toggle("CAMP_COUNTDOWN_TOGGLE", "campCountdown"),
    toggle("CAMP_HINT_TOGGLE", "campHint"),
    dependent(toggle("CAMP_SOUND", "campSound"), "campCountdown"),
  })
  addSlider(dependent({
    label = "CAMP_HINT_PAUSE",
    setting = "campHintPause",
    min = ns.CampFire.MIN_HINT_PAUSE,
    max = ns.CampFire.MAX_HINT_PAUSE,
    step = 1,
    get = function(db) return db.campHintPause end,
    set = function(value) ns.SetDeferred("campHintPause", value) end,
    format = function(value) return string.format(L.MINUTES, value) end,
  }, "campHint"))
  addTimerDisplayControls("CAMP", ns.CampDisplay, "camp")
end
if ns.FoodTimer.IsAvailable() then
  addSection("SECTION_FOOD")
  addToggles({
    toggle("FOOD_TIMER_TOGGLE", "foodTimer"),
    dependent(toggle("FOOD_SOUND", "foodSound"), "foodTimer"),
  })
  addTimerDisplayControls("FOOD", ns.FoodDisplay, "food")
end
if ns.SleepTimer.IsAvailable() then
  addSection("SECTION_SLEEP")
  addToggles({
    toggle("SLEEP_TIMER_TOGGLE", "sleepTimer"),
    advanced(toggle("SLEEP_STACK_NOTICE", "sleepStackNotice")),
    advanced(toggle("SLEEP_TIMER_SOUND", "sleepTimerSound")),
  })
  addTimerDisplayControls("SLEEP", ns.SleepDisplay, "sleep")
end

-- Reisen: Flugzeiten (eigene Messung je Strecke wie Leatrix Plus "Show flight times"), Schiffe und Zeppeline
addSubPage("COMFORT_PAGE_TRAVEL")
addSection("SECTION_FLIGHTS")
addToggles({
  toggle("FLIGHT_TIMER_TOGGLE", "flightTimer"),
  dependent(toggle("FLIGHT_SOUND", "flightSound"), "flightTimer"),
  dependent(toggle("FLIGHT_TOOLTIP_TOGGLE", "flightTimeTooltip"), "flightTimer"),
})
addTimerDisplayControls("FLIGHT", ns.FlightDisplay, "flight")

-- Schiffe und Zeppeline (Roadmap 440): gelernte Abfahrtszeiten, nicht in Retail
if ns.Transports.IsAvailable() then
  addSection("SECTION_TRANSPORT")
  addToggles({
    toggle("TRANSPORT_TIMERS_TOGGLE", "transportTimers"),
    dependent(toggle("TRANSPORT_MINIMAP_TOGGLE", "transportMinimap"), "transportTimers"),
    dependent(toggle("TRANSPORT_WORLDMAP_TOGGLE", "transportWorldMap"), "transportTimers"),
    dependent(toggle("TRANSPORT_NAMEPLATE_TOGGLE", "transportNameplate"), "transportTimers"),
    dependent(toggle("TRANSPORT_TOOLTIP_TOGGLE", "transportTooltip"), "transportTimers"),
    dependent(toggle("TRANSPORT_SHARE_TOGGLE", "transportShare"), "transportTimers"),
  })
  addHint("TRANSPORT_NAMEPLATE_HINT")
end

O.runExtensions("OPTIONS_TAB_TIME_DISPLAYS")
finishSubPages()
finishPage()
