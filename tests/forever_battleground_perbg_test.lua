-- Einstellungen je Schlachtfeld (LT-632, WoW Forever): eigener Wert nur im gewählten Schlachtfeld, sonst der globale;
-- Zurücksetzen entfernt ihn; Vorschau und Alteractal-Instanz liefern den Schlüssel.
local Settings = battleTime.BattlegroundSettings
local Status = battleTime.BattlegroundStatus
local state = wow.state
wow.login({ level = 20 })

expect("außerhalb: kein Schlachtfeld", Status.SettingsKey(), nil)
expect("außerhalb: global", Settings.Get("bgDisplayMarks"), true)

Settings.Set("av", "bgDisplayMarks", false)
expect("Alteractal gesetzt, WSG geerbt",
  tostring(Settings.Get("bgDisplayMarks", "av")) .. tostring(Settings.Get("bgDisplayMarks", "wsg")), "falsetrue")
expect("außerhalb weiter global", Settings.Get("bgDisplayMarks"), true)

state.instance = { name = "Alteractal", type = "pvp", mapID = 30 }
wow.fire("PLAYER_ENTERING_WORLD")
expect("im Alteractal: Schlüssel", Status.SettingsKey(), "av")
expect("im Alteractal: eigener Wert", Settings.Get("bgDisplayMarks"), false)
expect("Marken-Verbraucher liest ihn", battleTime.BattlegroundMarks.IsEnabled(), false)
addon.Set("bgDisplayMarks", false)
Settings.Set("av", "bgDisplayMarks", true)
expect("eigener Wert gewinnt gegen global aus", Settings.Get("bgDisplayMarks"), true)

state.instance = { name = "Warsongschlucht", type = "pvp", mapID = 489 }
expect("Warsong: Schlüssel", Status.SettingsKey(), "wsg")
expect("Warsong erbt global", Settings.Get("bgDisplayMarks"), false)

Settings.Reset("av", "bgDisplayMarks")
expect("zurückgesetzt", Settings.Stored("av", "bgDisplayMarks"), nil)
expect("leere Tabelle entfällt", addon.db.bgPer.av, nil)

state.instance = nil
Status.SetPreview("ds")
expect("Vorschau: Schlüssel", Status.SettingsKey(), "ds")
Status.SetPreview(nil)

-- Karten-Fenster mit eigenem Wert je Schlachtfeld (LT-630): Ausblenden und Schnellmenü ändern den Wert der Warsong
local Hud = battleTime.BattlegroundMapHud
local Menu = addon.QuickMenu
C_Map = { GetBestMapForUnit = function() return 1460 end }
addon.Set("bgDisplay", true)
addon.Set("bgDisplayMap", false)
Settings.Set("wsg", "bgDisplayMap", true)
state.instance = { name = "Warsongschlucht", type = "pvp", mapID = 489 }
wow.fire("PLAYER_ENTERING_WORLD")
wow.advance(1) wow.update(1)
expect("Warsong: Karte mit eigenem Wert sichtbar", Hud.State().shown, true)
addon.Frames.Get("battlegroundmap").hide()
wow.advance(1) wow.update(1)
expect("Ausblenden: Wert der Warsong aus", Settings.Stored("wsg", "bgDisplayMap"), false)
expect("Ausblenden: Fenster weg", Hud.State().shown, false)
expect("global unverändert", addon.db.bgDisplayMap, false)
-- Schnellmenü: Haken zeigt den wirksamen Wert, Klick schaltet den der Warsong
local display = addon.Frames.Get("battleground").frame
display._scripts.OnMouseUp(display, "RightButton")
local mapEntry = Menu.State().entries[4]
expect("Schnellmenü: Karten-Schalter", mapEntry.label, "BG_MAP_HUD_TOGGLE")
expect("Haken = wirksamer Wert", mapEntry.checked, false)
mapEntry.row._scripts.OnClick(mapEntry.row)
expect("Klick: Wert der Warsong an", Settings.Stored("wsg", "bgDisplayMap"), true)
expect("Klick: global unverändert", addon.db.bgDisplayMap, false)
expect("Haken folgt", Menu.State().entries[4].checked, true)
display._scripts.OnMouseUp(display, "RightButton")
state.instance = nil
wow.fire("PLAYER_ENTERING_WORLD")
expect("keine Fehler", #wow.errors, 0)
