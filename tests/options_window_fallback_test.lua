-- LT-654: gespeicherte Seite gibt es nicht mehr (anderer Client, Reiter nicht geladen): das Fenster öffnet ohne Fehler
-- auf der ersten Seite und merkt sich ab dann die gezeigte.
local options = addon.OptionsWindow

wow.login()
LevelTimerDB.optionsWindows.LevelTimerOptions = { tab = "GIBT_ES_NICHT", sub = "AUCH_NICHT" }
SlashCmdList.LEVELTIMER("config")
local first = options.PageKeys()[1]
local tab, sub = options.CurrentPage()
expect("erster Reiter", tab, first.tab)
expect("erste Unterseite", sub, first.sub)
expect("gemerkt: gezeigte Seite", LevelTimerDB.optionsWindows.LevelTimerOptions.tab, first.tab)
LevelTimerOptions:Hide()
expect("keine Fehler", #wow.errors, 0)
