-- Schlachtfeld-Verlauf (LT-596, Classic Era): kein GetActiveMatchState, Ende = GetBattlefieldWinner, Werte aus
-- GetBattlefieldScore.
local History = battleTime.BattlegroundHistory
local state = wow.state

wow.login({ level = 20 })
state.faction = "Horde"
state.instance = { name = "Warsongschlucht", type = "pvp" }
state.reputation = { [889] = 200 }
wow.fire("PLAYER_ENTERING_WORLD")
state.scores = { { name = state.name, faction = 0, classToken = state.class, killingBlows = 3, honorableKills = 9,
  deaths = 2, honorGained = 120, damageDone = wow.SECRET, healingDone = 0 } }
wow.advance(3) wow.update(3)
expect("laufend: kein Eintrag", #History.GetAll(), 0)

state.battlefieldWinner = 0
state.reputation = { [889] = 235 }
wow.advance(3) wow.update(3)
expect("ein Eintrag", #History.GetAll(), 1)
local match = History.GetAll()[1]
expect("Sieg der Horde", match.result, "win")
expect("Fraktion", match.faction, "Horde")
expect("Ruf über GetFactionInfoByID", match.rep, 35)
expect("KB", match.kb, 3)
expect("HK", match.hk, 9)
expect("Schaden geheim = nil", match.damage, nil)
expect("Marken unbekannt ohne Zählung ist 0", match.marks, 0)
wow.advance(3) wow.update(3)
expect("weiter ein Eintrag", #History.GetAll(), 1)

state.battlefieldWinner = 255  -- Unentschieden
wow.advance(600)  -- nächste Partie: Warteschlange, Vorbereitung, Spiel
wow.fire("PLAYER_ENTERING_WORLD")
wow.advance(3) wow.update(3)
expect("zweite Partie unentschieden", History.GetAll()[2].result, "unknown")
expect("keine Lua-Fehler", #wow.errors, 0)
