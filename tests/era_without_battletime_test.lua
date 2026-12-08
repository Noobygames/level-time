-- Level Time ohne Battle Time (Addon fehlt oder ist aus): lädt ohne Fehler, kein Schlachtfeld-Abschnitt in den
-- Einstellungen, im Schlachtfeld bleibt der Reiter Instanz ohne Schlachtfeld-Ansicht.
local state = wow.state

expectTrue("Battle Time nicht geladen", BattleTimeAPI == nil)
wow.login({ level = 20 })
expect("kein Schlachtfeld-Abschnitt", #addon.OptionsWindow.Search(addon.L.BG_DISPLAY_TOGGLE), 0)

state.instance = { name = "Warsongschlucht", type = "pvp" }
wow.fire("PLAYER_ENTERING_WORLD")
wow.advance(3) wow.update(3)
expect("keine Lua-Fehler", #wow.errors, 0)

-- Profil-Import ohne Battle Time: einfache bg*-Werte bleiben für später erhalten, Tabellen und andere Schlüssel nicht
local Profiles = addon.Profiles
local name = Profiles.Import(addon.Serializer.Encode("profile", { name = "PvP", settings = {
  bgDisplay = true, bgOverview = false, bgBroken = { 1 }, unknownKey = 1 } }))
local imported = LevelTimerDB.profiles[name]
expect("bg-Wert bleibt", imported.bgDisplay, true)
expect("bg-Wert false bleibt", imported.bgOverview, false)
expect("bg-Tabelle verworfen", imported.bgBroken, nil)
expect("Unbekanntes verworfen", imported.unknownKey, nil)
