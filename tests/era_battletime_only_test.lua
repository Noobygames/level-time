-- Battle Time allein (ohne Level Time, Classic Era): eigener Unterbau aus LevelTimer_Core, Einstellungen und Partien in
-- BattleTimeDB; Anzeige, Verlauf und eigene Texte laufen ohne den Namespace von Level Time.
local History = battleTime.BattlegroundHistory
local state = wow.state

expectTrue("Level Time nicht geladen", LevelTimerAPI == nil)
expectTrue("eigener Unterbau", not battleTime.HOSTED and battleTime.RegisterEvent ~= nil)

wow.login({ level = 20 })
expectTrue("Einstellungen in BattleTimeDB", battleTime.db == BattleTimeDB.settings)
expect("Standardwert angemeldet", BattleTimeDB.settings.bgMapTimers, true)
expectTrue("eigene Texte", battleTime.L.BG_SHARE_LOCAL ~= "BG_SHARE_LOCAL")

battleTime.Set("bgDisplay", true)
state.battlefieldQueues = { { status = "queued", mapName = "Warsongschlucht", waited = 125000, estimated = 0 } }
wow.advance(1) wow.update(1)
expect("Anzeige: Warteschlange", battleTime.BattlegroundDisplay.Text(),
  string.format(battleTime.L.BG_QUEUE_LINE, "Warsongschlucht", "2:05"))

state.battlefieldQueues = nil
state.faction = "Horde"
state.instance = { name = "Warsongschlucht", type = "pvp" }
wow.fire("PLAYER_ENTERING_WORLD")
state.scores = { { name = state.name, faction = 0, classToken = state.class, killingBlows = 3, honorableKills = 9,
  deaths = 2, honorGained = 120, damageDone = 5000, healingDone = 0 } }
wow.advance(3) wow.update(3)

state.battlefieldWinner = 0
wow.advance(3) wow.update(3)
expect("Partie gespeichert", #History.GetAll(), 1)
expect("in BattleTimeDB", #BattleTimeDB.characters[battleTime.characterKey].battlegrounds, 1)
expect("Ehre aus der Rangliste", History.GetAll()[1].honor, 120)

-- Eigene Fenster und /bt (Era: ohne Rangliste, die Schalter dafür fehlen)
expectTrue("Minimap-Knopf allein", battleTime.MinimapButtonFrame ~= nil)
SlashCmdList.BATTLETIME("")
expectTrue("/bt öffnet die Einstellungen", battleTime.OptionsWindow.panel:IsShown())
expectTrue("keine Rangliste in Era", #battleTime.OptionsWindow.Search(battleTime.L.BG_OVERVIEW_TOGGLE) == 0)
SlashCmdList.BATTLETIME("history")
expectTrue("/bt history öffnet den Verlauf", battleTime.BattlegroundHistoryWindow.Panel():IsShown())
expect("Partie in der Tabelle", #wow.shownTable():GetVisibleRecords(), 1)
expect("keine Lua-Fehler", #wow.errors, 0)
