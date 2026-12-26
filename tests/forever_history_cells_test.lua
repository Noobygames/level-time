-- Historie: Zellen und Sortierung jeder Spalte aller Tabellen aus UI/HistoryTables.lua. Je Tabelle drei Zeilen, deren
-- Werte mit der Zeile steigen (Faktor 2, 9, 10: als Text sortiert stünde 10 vor 2). Geprüft wird die mittlere Zeile
-- Zelle für Zelle, die Summenzeile und jede Spalte in beiden Sortierrichtungen.
-- Auch von era_history_cells_test.lua geladen (dort zusätzlich Beinahe-Tode, ohne "Gut erholt").
local Stats, L = addon.Stats, addon.L
local HistoryWindow = addon.HistoryWindow
local FACTORS = { 2, 9, 10 }
local GOLD = 10000

wow.state.clock = os.time({ year = 2026, month = 10, day = 14, hour = 12 })
wow.login({ level = 20, playedSeconds = 0, zone = "Startgebiet" })
local character = addon.character

local function at(day) return os.time({ year = 2026, month = 10, day = day, hour = 8, min = 30 }) end

-- Drei Datensätze build(faktor, name)
local function rows(build)
  local list = {}
  for index, name in ipairs({ "Anton", "Berta", "Cesar" }) do list[index] = build(FACTORS[index], name) end
  return list
end

---------------------------------------------------------------------------
-- Prüfung einer Tabelle
---------------------------------------------------------------------------
local function split(line)
  local cells = {}
  for cell in (line .. L.CSV_SEPARATOR):gmatch("(.-)" .. L.CSV_SEPARATOR) do cells[#cells + 1] = cell end
  return cells
end

-- spec = { tab, id = function(record) -> Kennung oder nil (Zeile zählt nicht), order = Kennungen aufsteigend,
--   cells = { [Spalte] = Text der Zeile order[2] }, summary = Werte der Summenzeile (Kpis) optional,
--   hint = Hinweis unter der Tabelle optional }
local function checkTable(spec)
  local name = L[spec.tab]
  expectTrue(name .. ": Ansicht da", HistoryWindow.ShowView(spec.tab))
  local view = wow.shownTable()
  local lines = {}
  for line in view:BuildCsv():gmatch("[^\n]+") do lines[#lines + 1] = split(line) end

  local position
  for index, record in ipairs(view:GetVisibleRecords()) do
    if spec.id(record) == spec.order[2] then position = index + 1 end
  end
  expectTrue(name .. ": Zeile da", position ~= nil)
  local actual, count = {}, 0
  for index, header in ipairs(lines[1]) do actual[header] = lines[position][index] end
  for header, text in pairs(spec.cells) do
    count = count + 1
    expect(name .. ": " .. header, actual[L[header]], text)
  end
  expect(name .. ": alle Spalten geprüft", count, #lines[1])

  local function order()
    local ids = {}
    for _, record in ipairs(view:GetVisibleRecords()) do ids[#ids + 1] = spec.id(record) end
    return table.concat(ids, " ")
  end
  local ascending = table.concat(spec.order, " ")
  local descending = {}
  for index = #spec.order, 1, -1 do descending[#descending + 1] = spec.order[index] end
  descending = table.concat(descending, " ")
  for index, header in ipairs(lines[1]) do
    view:SortBy(index)
    local first = order()
    view:SortBy(index)
    local second = order()
    local label = name .. ": " .. header .. " (" .. first .. " / " .. second .. ")"
    expectTrue(label .. " aufsteigend", first == ascending or second == ascending)
    expectTrue(label .. " absteigend", first == descending or second == descending)
  end
  for index, text in ipairs(spec.summary or {}) do
    local kpi = view:Kpis()[index]
    expect(name .. ": Summenzeile " .. index, kpi and kpi.value, text)
  end
  if spec.hint then expect(name .. ": Hinweis", select(2, view:HintLines()):GetText(), spec.hint) end
end

---------------------------------------------------------------------------
-- Level, Timeline, Sessions
---------------------------------------------------------------------------
local FOREVER = addon.Client.IsForever()

-- Zähler wachsen mit f², XP-Anteile mit f³ (bei XP = 100 f² steigt so auch der Anteil), Zeitanteile mit f
local function counters(f)
  local square, cube = f * f, f * f * f
  return {
    [Stats.PVE_KILLS] = square, [Stats.DEATHS] = 2 * square, [Stats.QUESTS] = 3 * square,
    [Stats.MONEY_EARNED] = GOLD * square, [Stats.ITEMS_LOOTED] = 4 * square, [Stats.PVP_KILLS] = 5 * square,
    [Stats.HONOR_GAINED] = 6 * square, [Stats.CRIT_HITS] = square, [Stats.CRIT_HEALS] = 2 * square,
    [Stats.LOOT_VALUE] = 7 * GOLD * square, [Stats.SPENT_REPAIR] = GOLD / 10 * square,
    [Stats.COMBAT_SECONDS] = 10 * f, [Stats.TAXI_SECONDS] = 5 * f, [Stats.AFK_SECONDS] = 4 * f,
    [Stats.IDLE_SECONDS] = 3 * f, [Stats.DEAD_SECONDS] = 2 * f, [Stats.WELL_FED_SECONDS] = 6 * f,
    [Stats.WELL_RESTED_SECONDS] = 7 * f,
    [Stats.XP_KILLS] = cube, [Stats.XP_QUESTS] = 2 * cube, [Stats.XP_EXPLORE] = 3 * cube, [Stats.XP_GATHER] = 4 * cube,
    [Stats.XP_WORLD] = 5 * cube, [Stats.XP_DUNGEON] = 6 * cube, [Stats.XP_RAID] = 7 * cube,
    [Stats.XP_BATTLEGROUND] = 8 * cube,
  }
end

for _, f in ipairs(FACTORS) do
  character.levelHistory[f] = { level = f, seconds = 60 * f, xp = 100 * f * f, counters = counters(f),
    completedAt = at(f), totalPlayed = 3600 * f, partial = f == 9 or nil }
end
checkTable({ tab = "HISTORY_TAB_LEVELS", order = { 2, 9, 10 },
  id = function(record) return not record.isCurrent and record.level or nil end,
  cells = {
    HISTORY_LEVEL = "9*", HISTORY_TIME = "9m 00s", HISTORY_XP_RATE = "54.0k", HISTORY_PVE = "81",
    HISTORY_DEATHS = "162", HISTORY_QUESTS = "243", HISTORY_GOLD = "81g", HISTORY_KILL_RATE = "540",
    HISTORY_ITEMS_LOOTED = "324", HISTORY_ITEM_RATE = "2.2k", HISTORY_PVP = "405", HISTORY_HONOR = "486",
    HISTORY_CRITS = "243", HISTORY_COMBAT = "1m 30s", HISTORY_TAXI = "45s", HISTORY_AFK = "36s", HISTORY_IDLE = "27s",
    HISTORY_DEAD = "18s", HISTORY_REST = "5m 24s", HISTORY_WELL_FED = "54s",
    HISTORY_WELL_RESTED = FOREVER and "1m 03s" or nil, HISTORY_XP = "8.1k", HISTORY_XP_KILLS = "9%",
    HISTORY_XP_QUESTS = "18%", HISTORY_XP_EXPLORE = "27%", HISTORY_XP_GATHER = "36%", HISTORY_XP_WORLD = "45%",
    HISTORY_XP_DUNGEON = "54%", HISTORY_XP_RAID = "63%", HISTORY_XP_BATTLEGROUND = "72%",
  },
  summary = { "21m 00s" }, hint = L.LEVELS_PARTIAL_HINT })

checkTable({ tab = "HISTORY_TAB_TIMELINE", order = { 3, 10, 11 }, id = function(record) return record.reachedLevel end,
  cells = { HISTORY_REACHED_LEVEL = "10", HISTORY_REACHED = "09.10. 08:30", HISTORY_TOTAL_PLAYED = "9h 00m",
    HISTORY_LEVEL_DURATION = "9m 00s" },
  summary = { "3 Einträge" } })

character.sessionHistory = rows(function(f)
  return { startedAt = at(f), endedAt = at(f) + 60 * f, seconds = 60 * f, startLevel = f, endLevel = f + 1,
    xp = 100 * f * f, counters = counters(f) }
end)
checkTable({ tab = "HISTORY_TAB_SESSIONS", order = { 2, 9, 10 },
  id = function(record) return not record.isCurrent and record.startLevel or nil end,
  cells = {
    HISTORY_START = "09.10. 08:30", HISTORY_TIME = "9m 00s", HISTORY_LEVEL = "9-10", HISTORY_XP_RATE = "54.0k",
    HISTORY_PVE = "81", HISTORY_DEATHS = "162", HISTORY_QUESTS = "243", HISTORY_GOLD = "81g",
    HISTORY_KILL_RATE = "540", HISTORY_ITEMS_LOOTED = "324", HISTORY_ITEM_RATE = "2.2k", HISTORY_LOOT_VALUE = "567g",
    HISTORY_PVP = "405", HISTORY_HONOR = "486", HISTORY_CRITS = "243",
  } })

---------------------------------------------------------------------------
-- Journal
---------------------------------------------------------------------------
local NAMES = { "Anton", "Berta", "Cesar" }
local function byName(record) return record.name end

local KINDS = { Anton = { classification = "elite" }, Berta = { kind = addon.Journal.PVP },
  Cesar = { classification = "rare" } }
character.killLog = rows(function(f, name)
  return { time = at(f), name = name, kind = KINDS[name].kind or addon.Journal.PVE,
    classification = KINDS[name].classification, level = f, zone = name .. "wald" }
end)
checkTable({ tab = "HISTORY_TAB_KILLS", order = NAMES, id = byName,
  cells = { HISTORY_WHEN = "09.10. 08:30:00", HISTORY_NAME = "Berta", HISTORY_KIND = "PvP", HISTORY_LEVEL = "9",
    HISTORY_ZONE = "Bertawald" },
  summary = { "3 Einträge" } })

character.deathLog = rows(function(f, name)
  return { time = at(f), killer = name, spell = "Biss", level = f, zone = name .. "wald", x = (10 + f) / 100, y = 0.5,
    lastWords = name .. "!" }
end)
checkTable({ tab = "HISTORY_TAB_DEATHS", order = NAMES, id = function(record) return record.killer end,
  cells = { HISTORY_WHEN = "09.10. 08:30:00", HISTORY_CAUSE = "Berta (Biss)", HISTORY_LEVEL = "9",
    HISTORY_ZONE = "Bertawald", HISTORY_PLACE = "19.0, 50.0", HISTORY_LAST_WORDS = "Berta!" } })

character.questLog = rows(function(f, name)
  return { time = at(f), questID = f, name = name, xp = 1000 * f, money = GOLD * f, level = f, zone = name .. "wald" }
end)
checkTable({ tab = "HISTORY_TAB_QUESTS", order = NAMES, id = byName,
  cells = { HISTORY_WHEN = "09.10. 08:30:00", HISTORY_QUEST = "Berta", HISTORY_XP = "9.0k", HISTORY_GOLD = "9g",
    HISTORY_LEVEL = "9", HISTORY_ZONE = "Bertawald" } })

character.lootLog = rows(function(f, name)
  return { time = at(f), name = name, quantity = f, value = 10203, source = name .. "bär", rollChoice = "need",
    roll = 10 * f, level = f }
end)
checkTable({ tab = "HISTORY_TAB_LOOT", order = NAMES, id = byName,
  cells = { HISTORY_WHEN = "09.10. 08:30:00", HISTORY_ITEM = "Berta", HISTORY_QUANTITY = "9",
    HISTORY_SELL_VALUE = "9g 18s 27k", HISTORY_SOURCE = "Bertabär",
    HISTORY_ROLL = addon.LootRollDisplay.IconText("need", 12) .. " 90", HISTORY_LEVEL = "9" } })

character.rollLog = rows(function(f, name)
  return { time = at(f), name = name, winner = name .. "lein", winnerClass = "MAGE", winnerChoice = "need",
    winnerRoll = 10 * f, ownChoice = "greed", ownRoll = f, instance = name .. "burg", difficulty = "Normal" }
end)
checkTable({ tab = "HISTORY_TAB_ROLLS", order = NAMES, id = byName,
  cells = { HISTORY_WHEN = "09.10. 08:30:00", HISTORY_ITEM = "Berta", HISTORY_ROLL_WINNER = "Bertalein",
    HISTORY_ROLL = addon.LootRollDisplay.IconText("need", 12) .. " 90",
    HISTORY_ROLL_OWN = addon.LootRollDisplay.IconText("greed", 12) .. " 9",
    HISTORY_ROLL_PLACE_HEADER = "Bertaburg (Normal)" } })

-- Schwarzfelsspitze (10 Spieler, kein Reset), Zul'Gurub (20, alle 3 Tage), Onyxias Hort (40, alle 5 Tage)
local zulGurub = addon.InstanceBosses.List(309, 148)
local INSTANCES = { Anton = { 229, 1, "1" }, Berta = { 309, 148, zulGurub[1] .. "," .. zulGurub[2] },
  Cesar = { 249, 9, "1,2,3" } }
character.instanceLog = rows(function(f, name)
  local mapID, difficultyID, bosses = unpack(INSTANCES[name])
  return { time = at(f), name = name, instanceType = "party", seconds = 60 * f, xp = 100 * f * f, level = f,
    mapID = mapID, difficultyID = difficultyID, bosses = bosses,
    counters = { kills = f * f, deaths = 2 * f * f, reputation = 3 * f * f } }
end)
checkTable({ tab = "HISTORY_TAB_INSTANCES", order = NAMES, id = byName,
  cells = { HISTORY_WHEN = "09.10. 08:30:00", HISTORY_INSTANCE = "Berta", HISTORY_TIME = "9m 00s", HISTORY_XP = "8.1k",
    HISTORY_XP_RATE = "54.0k", HISTORY_KILLS = "81", HISTORY_DEATHS = "162", HISTORY_BOSSES = "2/10",
    HISTORY_LEVEL = "9", HISTORY_REPUTATION = "243", HISTORY_INSTANCE_SIZE = "20",
    HISTORY_INSTANCE_RESET = "Alle 3 Tage" },
  summary = { "21m 00s", "18.5k" } })

-- Zeilenklick und Knopf öffnen das Fenster Dungeon- und Raid-Runs, der Klick mit dem Lauf der Zeile
local InstanceRunWindow = addon.InstanceRunWindow
local instanceView = wow.shownTable()
local firstRow = wow.findFrame(function(frame)
  return rawget(frame, "_parent") == instanceView and frame._scripts.OnMouseUp ~= nil and rawget(frame, "cells") ~= nil
end)
firstRow._scripts.OnMouseUp(firstRow, "LeftButton")
expect("Zeilenklick öffnet das Run-Fenster", InstanceRunWindow.IsShown(), true)
expect("Zeilenklick: Lauf der Zeile", InstanceRunWindow.Parts().selected, instanceView:GetVisibleRecords()[1].time)
InstanceRunWindow.Toggle()
expect("Run-Fenster wieder zu", InstanceRunWindow.IsShown(), false)
expectTrue("Knopf da", wow.click(L.DUNGEON_RUNS_OPEN))
expect("Knopf öffnet das Run-Fenster", InstanceRunWindow.IsShown(), true)
InstanceRunWindow.Toggle()

if addon.NearDeath.IsAvailable() then
  character.nearDeathLog = rows(function(f, name)
    return { time = at(f), lowestPercent = f, killer = name, level = f, zone = name .. "wald" }
  end)
  checkTable({ tab = "HISTORY_TAB_NEAR_DEATHS", order = NAMES, id = function(record) return record.killer end,
    cells = { HISTORY_WHEN = "09.10. 08:30:00", HISTORY_LOWEST_HEALTH = "9%", HISTORY_CAUSE = "Berta",
      HISTORY_LEVEL = "9", HISTORY_ZONE = "Bertawald" } })
end

---------------------------------------------------------------------------
-- Auswertung
---------------------------------------------------------------------------
for index, name in ipairs(NAMES) do
  local f = FACTORS[index]
  character.zoneStats[name] = { seconds = 60 * f, xp = 100 * f * f, kills = f * f, deaths = 2 * f * f,
    reputation = 3 * f * f }
  character.reputationGains = character.reputationGains or {}
  character.reputationGains[name] = { amount = 1000 * f, last = at(f) }
end
checkTable({ tab = "HISTORY_TAB_ZONES", order = NAMES,
  id = function(record) return INSTANCES[record.zone] and record.zone end,
  cells = { HISTORY_ZONE = "Berta", HISTORY_TIME = "9m 00s", HISTORY_XP = "8.1k", HISTORY_XP_RATE = "54.0k",
    HISTORY_KILLS = "81", HISTORY_DEATHS = "162", HISTORY_REPUTATION = "243" } })
checkTable({ tab = "HISTORY_TAB_REPUTATION", order = NAMES, id = function(record) return record.faction end,
  cells = { HISTORY_FACTION = "Berta", HISTORY_REPUTATION = "9.0k", HISTORY_WHEN = "09.10. 08:30:00" },
  summary = { "3 Einträge" } })

-- Zeiträume enthalten einander: heute (Mittwoch, 14.10.), Woche, Monat, gesamt (Summe der Level)
character.dailyStats = {
  ["2026-10-14"] = { moneyIn = GOLD, moneyOut = GOLD / 2, seconds = 100 },
  ["2026-10-13"] = { moneyIn = 3 * GOLD, moneyOut = GOLD / 2, seconds = 100 },
  ["2026-10-02"] = { moneyIn = 20 * GOLD, moneyOut = GOLD, seconds = 300 },
}

---------------------------------------------------------------------------
-- Charaktere
---------------------------------------------------------------------------
local AWAY_DAYS = { Anton = 40, Berta = 9, Cesar = 2 }
character.money = 5 * GOLD
for index, name in ipairs(NAMES) do
  local f = FACTORS[index]
  local levels = {}
  for level = 1, index do
    levels[level] = { level = level, seconds = 60 * f, xp = 100 * f * f, counters = { [Stats.PVE_KILLS] = f,
      [Stats.PVP_KILLS] = f, [Stats.DEATHS] = f, [Stats.MONEY_EARNED] = GOLD * f } }
  end
  LevelTimerStatsDB.characters[name .. "-Testrealm"] = {
    schemaVersion = addon.Database.CHARACTER_SCHEMA_VERSION, name = name, realm = "Testrealm", class = "MAGE",
    currentLevel = { level = 10 + f, seconds = 0, xp = 0, counters = {} }, levelHistory = levels, sessionHistory = {},
    money = GOLD * f, played = 3600 * f, lastSeen = wow.state.clock - AWAY_DAYS[name] * 24 * 3600,
    restSnapshot = { time = wow.state.clock, rested = 100 * f, xpMax = 1000, resting = false, full = 1.5 },
    coverage = { untracked = 3600 * f - 360 * f * index, lastPlayed = 3600 * f, gaps = 0, rollbacks = 0 },
  }
end
checkTable({ tab = "HISTORY_TAB_MONEY", order = { "day", "week", "month", "total" },
  id = function(record) return record.period end,
  cells = { HISTORY_PERIOD = "Diese Woche", HISTORY_INCOME = "4g", HISTORY_SPENDING = "1g", HISTORY_BALANCE = "+3g",
    HISTORY_GOLD_PER_HOUR = "72g", HISTORY_TIME = "3m 20s" },
  summary = { "Gold aller Charaktere: 26g (4)" } })
checkTable({ tab = "HISTORY_TAB_CHARACTERS", order = NAMES,
  id = function(record) return record.key ~= addon.characterKey and record.key:match("^[^-]+") or nil end,
  cells = { HISTORY_CHARACTER_NAME = "Berta - Testrealm", HISTORY_LEVEL = "19", HISTORY_RESTED = "90%",
    HISTORY_GOLD = "9g", HISTORY_TOTAL_PLAYED = "9h 00m", HISTORY_LAST_SEEN = "vor 9 T.", HISTORY_LEVELS_DONE = "2",
    HISTORY_AVERAGE_LEVEL_TIME = "9m 00s", HISTORY_XP_RATE = "54.0k", HISTORY_KILLS = "36", HISTORY_DEATHS = "18",
    HISTORY_INCOME = "18g", HISTORY_COVERAGE = "20%" },
  summary = { "4 Einträge" }, hint = string.format(L.ALTS_LONG_AWAY_HINT, 1, 30) })

-- Persönliche Rekorde (Ansicht in Speedrun/SpeedrunViews.lua): Session-XP/h, Dungeon-Run, 60 Minuten; vierte Art leer
local RECORD_KINDS = { Anton = "bestSessionRate", Berta = "bestInstanceRate", Cesar = "bestHour" }
LevelTimerStatsDB.personalRecords = {}
for index, name in ipairs(NAMES) do
  local f = FACTORS[index]
  LevelTimerStatsDB.personalRecords[RECORD_KINDS[name]] = { value = 1000 * f, characterKey = name .. "-Testrealm",
    at = at(f), level = f }
end
checkTable({ tab = "HISTORY_TAB_PERSONAL_RECORDS", order = NAMES,
  id = function(record) return record.characterKey and record.characterKey:match("^[^-]+") end,
  cells = { HISTORY_RECORD = "Bester Dungeon-Run (XP/h)", HISTORY_VALUE = "9.0k XP/h",
    HISTORY_CHARACTER_NAME = "Berta - Testrealm", HISTORY_LEVEL = "9", HISTORY_WHEN = "09.10. 08:30:00" } })
