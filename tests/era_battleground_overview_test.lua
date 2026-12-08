-- Schlachtfeld-Übersicht (LT-593, Classic Era): ohne Rangliste-Schnittstelle gibt es sie nicht, ohne Fehler.
local Overview = battleTime.BattlegroundOverview
wow.login({ level = 20 })
expect("Era: nicht verfügbar", Overview.IsAvailable(), false)
wow.state.instance = { name = "Warsongschlucht", type = "pvp" }
LevelTimer_BattlegroundOverview("down")
expect("Era: keine Übersicht", Overview.IsShown(), false)
wow.fire("PLAYER_ENTERING_WORLD")
expect("Era: Tab bleibt frei", battleTime.BattlegroundKey.IsActive(), false)
expect("keine Lua-Fehler", #wow.errors, 0)
