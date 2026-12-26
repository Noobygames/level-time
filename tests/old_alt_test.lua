-- Twink mit Daten aus v1.x (Schema 3, ohne Journale, Zonen- und Tageswerte): Historie und
-- Graphen funktionieren, obwohl er nicht eingeloggt ist.
LevelTimerStatsDB = { characters = { ["Alt-Realm"] = {
  schemaVersion = 3, name = "Alt", realm = "Realm", class = "MAGE",
  currentLevel = { level = 12, counters = { pveKills = 3 } },
  levelHistory = { [11] = { level = 11, seconds = 900, xp = 8800, counters = { pveKills = 20 } } },
  sessionHistory = {},
} } }
wow.login({ name = "Main", realm = "Realm" })

local History, Analysis = addon.History, addon.Analysis
local key = "Alt-Realm"
local levels = History.GetLevelRecords(key)
expect("Level: laufendes und abgeschlossenes", #levels, 2)
expect("laufendes Level", levels[1].level, 12)
expect("laufendes Level: Kills", levels[1].counters.pveKills, 3)
expect("Level 11: Kills", levels[2].counters.pveKills, 20)
local milestones = History.GetMilestones(key)
expect("Timeline: ein Level-Up", #milestones, 1)
expect("Timeline: erreichtes Level", milestones[1].reachedLevel, 12)
expect("Timeline: Dauer", milestones[1].seconds, 900)
expect("keine Sessions", #History.GetSessionRecords(key), 0)
expect("keine Instanzen", #History.GetInstanceLog(key), 0)

local times, rates = Analysis.TimePerLevel(key), Analysis.XpRatePerLevel(key)
expect("Graph Zeit: Level 11", times[1].label .. " " .. times[1].text, "11 15m 00s")
expect("Graph Zeit: laufendes Level mit Vorgabe 0", times[2].label .. " " .. times[2].text, "12 0s")
expect("Graph Zeit: laufendes Level hervorgehoben", times[2].highlight, true)
expect("Graph XP/h: 8800 XP in 15 Minuten", rates[1].text, "35.2k")
expect("Graph XP/h: laufendes Level unbekannt", rates[2].unknown, true)
-- Ohne Tageswerte: alle Tage und Wochen da, mit 0
for getter, count in pairs({ KillsPerDay = 30, PlayTimePerDay = 14, PlayTimePerWeek = 8 }) do
  local items = Analysis[getter](key)
  expect(getter .. ": Säulen", #items, count)
  for _, item in ipairs(items) do expect(getter .. " " .. item.label .. ": 0", item.value, 0) end
end
for _, getter in ipairs({ "SessionXpTimeline", "TopKills", "DeathCauses" }) do
  expect(getter .. ": leer", #Analysis[getter](key), 0)
end
expect("keine Zonen", #addon.Zones.GetRecords(key), 0)
local comparison = History.GetCharacterComparison()
expect("Vergleich: beide Charaktere", #comparison, 2)
expect("Vergleich: Twink mit abgeschlossenem Level zuerst", comparison[1].key, key)
expect("Vergleich: Zeit je Level", comparison[1].averageLevelSeconds, 900)
expect("Vergleich: Kills aller Level", comparison[1].counters.pveKills, 23)
expect("Twink auf aktuellem Schema", LevelTimerStatsDB.characters[key].schemaVersion,
  addon.Database.CHARACTER_SCHEMA_VERSION)
