-- LT-654: Einstellungsfenster mit Griff in der Größe ziehbar; Größe, Position und zuletzt gezeigte Seite bleiben über
-- /reload erhalten (LevelTimerDB.optionsWindows, nicht im Profil).
local options = addon.OptionsWindow
local panel = LevelTimerOptions

UIParent:SetHeight(1080)  -- Bildschirm, damit die gespeicherte Höhe unter der Grenze (90 %) liegt
wow.login()
addon.Set("optionsAdvanced", true)

-- Zustand wie nach einem /reload: vor dem ersten Öffnen gespeichert
LevelTimerDB.optionsWindows.LevelTimerOptions = {
  width = 5000, height = 420, point = "TOPLEFT", relativePoint = "TOPLEFT", x = 50, y = -60,
  tab = "OPTIONS_TAB_HINTS", sub = "OPTIONS_PAGE_LEVEL_UP",
}
SlashCmdList.LEVELTIMER("config")
local tab, sub = options.CurrentPage()
expect("letzte Seite wieder offen", sub, "OPTIONS_PAGE_LEVEL_UP")
expect("ihr Reiter", tab, "OPTIONS_TAB_HINTS")
expect("Höhe wie gespeichert", panel:GetHeight(), 420)
local width = panel:GetWidth()
expectTrue("Breite begrenzt", width < 5000 and width >= 1000)
local point = panel._points[1]
expect("Position: Anker", point[1], "TOPLEFT")
expect("Position: x", point[4], 50)
expect("Position: y", point[5], -60)

-- Seitenwechsel wird gemerkt
options.ShowPage("OPTIONS_PAGE_REMINDERS")
expect("Seite gespeichert", LevelTimerDB.optionsWindows.LevelTimerOptions.sub, "OPTIONS_PAGE_REMINDERS")

-- Verschieben speichert die Position
panel:ClearAllPoints()
panel:SetPoint("CENTER", UIParent, "CENTER", 10, 20)
panel._scripts.OnDragStop(panel)
local state = LevelTimerDB.optionsWindows.LevelTimerOptions
expect("verschoben: Anker", state.point, "CENTER")
expect("verschoben: x", state.x, 10)

-- Griff: schmaler als die Texte geht nicht, Höhe folgt der Maus
local grip = options.sizeGrip
wow.state.cursorX, wow.state.cursorY = 500, 300
grip._scripts.OnMouseDown(grip, "LeftButton")
wow.state.cursorX, wow.state.cursorY = -5000, 250
grip._scripts.OnUpdate(grip, 0)
grip._scripts.OnMouseUp(grip, "LeftButton")
expectTrue("nie schmaler als die Texte", state.width >= 320 and state.width <= width)
expect("Höhe gezogen", state.height, 470)
expect("Griff verankert oben links", panel._points[1][1], "TOPLEFT")

-- Grenzen bei jedem Refresh neu (Sprache, Bildschirm): zu große gespeicherte Höhe wird begrenzt
state.height = 5000
options.Refresh(LevelTimerDB)
expect("Höhe begrenzt", panel:GetHeight(), 680)

panel:Hide()
expect("keine Fehler", #wow.errors, 0)
