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
expect("keine Fehler", #wow.errors, 0)
