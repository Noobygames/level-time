-- Level Time Goals: umbenannter Charakter (gleiche GUID, LT-544). Laufende und erreichte Ziele, die Punkte gekürzter
-- Ziele und gemerkte Questbelohnungen ziehen unter den neuen Schlüssel um.
local GUID = "Player-1-AAAA"
local OLD, NEW = "Altname-Testrealm", "Neuname-Testrealm"

wow.login({ level = 10, name = "Altname", guid = GUID })
local Goals, Rewards = streamGoal.Goals, streamGoal.Rewards
StreamGoalDB.goals = {
  { id = 1, kind = "custom", text = "läuft", status = Goals.ACTIVE, character = OLD },
  { id = 2, kind = "custom", text = "erreicht", status = Goals.DONE, points = 25, character = OLD },
  { id = 3, kind = "custom", text = "fremd", status = Goals.DONE, points = 5, character = "Anderer-Testrealm" },
}
StreamGoalDB.trimmedPoints = { [OLD] = 10 }
StreamGoalDB.questRewards = { [OLD] = { 4711 } }
expect("Punkte unter altem Namen", Rewards.TotalPoints(OLD), 35)
wow.logout()

wow.login({ level = 10, name = "Neuname", guid = GUID })
expect("Level Time: neuer Schlüssel", addon.characterKey, NEW)
expect("laufendes Ziel umgezogen", StreamGoalDB.goals[1].character, NEW)
expect("erreichtes Ziel umgezogen", StreamGoalDB.goals[2].character, NEW)
expect("fremdes Ziel bleibt", StreamGoalDB.goals[3].character, "Anderer-Testrealm")
expect("Punkte unter neuem Namen", Rewards.TotalPoints(NEW), 35)
expect("keine Punkte mehr unter altem Namen", Rewards.TotalPoints(OLD), 0)
expect("Questbelohnungen umgezogen", StreamGoalDB.questRewards[NEW][1], 4711)
expect("alte Questbelohnungen weg", StreamGoalDB.questRewards[OLD], nil)
expect("keine Lua-Fehler", #wow.errors, 0)
