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
-- Edit-Modus in Era: die Übersicht ist nicht registriert-verfügbar, ihre Vorschau (Rangliste) läuft nicht
local listed = false
for _, reg in ipairs(addon.Frames.All()) do if reg.id == "battlegroundOverview" then listed = true end end
expect("Era: nicht im Edit-Modus", listed, false)
addon.EditMode.Enter()
expect("Era: Edit-Modus ohne Fehler", #wow.errors, 0)
