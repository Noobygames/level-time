-- Tabellen der Historie: Level, Timeline, Sessions, Kills, Tode, Quests, Beute, Instanzen, Beinahe-Tode, Zonen, Charaktere.
-- Nur Spalten und Summenzeilen; die Tabelle selbst (Lazy Load, Sortieren, Filtern, CSV) ist TableView.lua. Level, Sessions
-- und Charaktere sind je eine Tabelle mit allen Spalten und Vorlagen (Chips) für die sichtbaren.
-- Die Summenzeile gilt für die gefilterten Zeilen. Weitere Ansichten (z.B. SpeedrunViews.lua) bauen
-- Tabellen ebenfalls mit TableView.Create und nutzen ClassColor/CountCells von hier.
local _, ns = ...
local HistoryTables = {}
ns.HistoryTables = HistoryTables
local L = ns.L
local Format = ns.Format
local TableView = ns.TableView
local Experience = ns.Experience
local Stats = ns.Stats
local History = ns.History
local Journal = ns.Journal

local WHITE = ns.Theme.COLORS.text
local LEFT = "LEFT"

---------------------------------------------------------------------------
-- Spalten (Aufbau siehe TableView.lua)
---------------------------------------------------------------------------
local function counter(record, name)
  return record.counters[name] or 0
end

local function dateTime(format, timestamp)
  return timestamp and date(format, timestamp) or ""
end

local function durationColumn(width)
  return { header = "HISTORY_TIME", width = width, value = function(r)
    return r.seconds and Format.Duration(r.seconds) or "?"
  end, sort = function(r) return r.seconds end }
end

local function xpRateColumn(width)
  return { header = "HISTORY_XP_RATE", width = width, value = function(r)
    local rate = Experience.RecordRate(r)
    return rate and Format.Number(rate) or "-"
  end, sort = Experience.RecordRate }
end

local function counterColumn(header, name, width)
  return { header = header, width = width, value = function(r) return counter(r, name) end }
end

-- Crits gesamt (Schaden und Heilung)
local function critsColumn(width)
  return { header = "HISTORY_CRITS", width = width, value = function(r)
    return Format.Number(counter(r, Stats.CRIT_HITS) + counter(r, Stats.CRIT_HEALS))
  end, sort = function(r) return counter(r, Stats.CRIT_HITS) + counter(r, Stats.CRIT_HEALS) end }
end

-- Anzahl je Stunde eines Eintrags (Kills, Gegenstände), über dieselbe Spielzeit wie XP/h (Experience.CountRate)
local function recordCountRate(r, name)
  return Experience.CountRate(counter(r, name), Experience.RecordRateSeconds(r))
end

local function perHourColumn(header, name, width)
  return { header = header, width = width, value = function(r)
    local rate = recordCountRate(r, name)
    return rate and Format.Number(rate) or "-"
  end, sort = function(r) return recordCountRate(r, name) end }
end

local function moneyColumn(header, name, width)
  return { header = header, width = width, value = function(r)
    return Format.Gold(counter(r, name))
  end, sort = function(r) return counter(r, name) end }
end

local function goldColumn(width)
  return moneyColumn("HISTORY_GOLD", Stats.MONEY_EARNED, width)
end

-- Teil-Level (nur teilweise erfasst, Coverage.lua) mit Kennzeichen; Hinweis LEVELS_PARTIAL_HINT
local PARTIAL_MARK = "*"

local function levelColumn(width)
  return { header = "HISTORY_LEVEL", width = width, value = function(r)
    return (r.level or "") .. (r.partial and PARTIAL_MARK or "")
  end,
    sort = function(r) return r.level end }
end

local function zoneColumn(width)
  return { header = "HISTORY_ZONE", width = width, align = LEFT, value = function(r) return r.zone or "" end }
end

local function whenColumn(width)
  return { header = "HISTORY_WHEN", width = width, value = function(r)
    return dateTime(L.DATE_TIME_FORMAT, r.time)
  end, sort = function(r) return r.time end }
end

local function levelRange(r)
  if not r.startLevel then return "" end
  if r.endLevel and r.endLevel ~= r.startLevel then
    return r.startLevel .. "-" .. r.endLevel
  end
  return r.startLevel
end

-- Zeitaufteilung je Level (TimeBreakdown.lua); Rest = Spielzeit minus aller Anteile
local function timePartColumn(header, name, width)
  return { header = header, width = width, value = function(r)
    return Format.Duration(counter(r, name))
  end, sort = function(r) return counter(r, name) end }
end

local function restSeconds(r)
  return ns.TimeBreakdown.RestOf(r.seconds, function(name) return counter(r, name) end)
end

-- XP-Quellen und Ort je Level (XpSources.lua): Anteile an der XP des Levels
local function xpPartColumn(header, name, width)
  return { header = header, width = width, value = function(r)
    return Format.Percent(counter(r, name), r.xp or 0)
  end, sort = function(r) return counter(r, name) end }
end

-- Eine Tabelle je Level mit allen Spalten (LT-586); die Vorlagen (Chips) wählen, welche sichtbar sind:
-- Kern, Kills & Items, Zeit, XP-Quellen. Die erste Vorlage ist der Standard.
local LEVEL_COLUMNS = {
  levelColumn(48),
  durationColumn(76),
  xpRateColumn(64),
  counterColumn("HISTORY_PVE", Stats.PVE_KILLS, 56),
  counterColumn("HISTORY_DEATHS", Stats.DEATHS, 56),
  counterColumn("HISTORY_QUESTS", Stats.QUESTS, 56),
  goldColumn(72),
  perHourColumn("HISTORY_KILL_RATE", Stats.PVE_KILLS, 64),
  counterColumn("HISTORY_ITEMS_LOOTED", Stats.ITEMS_LOOTED, 64),
  perHourColumn("HISTORY_ITEM_RATE", Stats.ITEMS_LOOTED, 64),
  counterColumn("HISTORY_PVP", Stats.PVP_KILLS, 64),
  counterColumn("HISTORY_HONOR", Stats.HONOR_GAINED, 64),
  critsColumn(56),
  timePartColumn("HISTORY_COMBAT", Stats.COMBAT_SECONDS, 62),
  timePartColumn("HISTORY_TAXI", Stats.TAXI_SECONDS, 62),
  timePartColumn("HISTORY_AFK", Stats.AFK_SECONDS, 62),
  timePartColumn("HISTORY_IDLE", Stats.IDLE_SECONDS, 62),
  timePartColumn("HISTORY_DEAD", Stats.DEAD_SECONDS, 62),
  { header = "HISTORY_REST", width = 62, value = function(r)
    local rest = restSeconds(r)
    return rest and Format.Duration(rest) or "?"
  end, sort = restSeconds },
  timePartColumn("HISTORY_WELL_FED", Stats.WELL_FED_SECONDS, 62),   -- Roadmap 485: aktive Zeit mit Buff
  { header = "HISTORY_XP", width = 56, value = function(r) return Format.Number(r.xp or 0) end,
    sort = function(r) return r.xp end },
  xpPartColumn("HISTORY_XP_KILLS", Stats.XP_KILLS, 48),
  xpPartColumn("HISTORY_XP_QUESTS", Stats.XP_QUESTS, 48),
  xpPartColumn("HISTORY_XP_EXPLORE", Stats.XP_EXPLORE, 48),
  xpPartColumn("HISTORY_XP_GATHER", Stats.XP_GATHER, 48),
  xpPartColumn("HISTORY_XP_WORLD", Stats.XP_WORLD, 48),
  xpPartColumn("HISTORY_XP_DUNGEON", Stats.XP_DUNGEON, 52),
  xpPartColumn("HISTORY_XP_RAID", Stats.XP_RAID, 48),
  xpPartColumn("HISTORY_XP_BATTLEGROUND", Stats.XP_BATTLEGROUND, 52),
}
if ns.Client.IsForever() then
  table.insert(LEVEL_COLUMNS, 21, timePartColumn("HISTORY_WELL_RESTED", Stats.WELL_RESTED_SECONDS, 62))
end

local LEVEL_TIME_PRESET = { "HISTORY_TIME", "HISTORY_COMBAT", "HISTORY_TAXI", "HISTORY_AFK", "HISTORY_IDLE",
  "HISTORY_DEAD", "HISTORY_REST", "HISTORY_WELL_FED" }
if ns.Client.IsForever() then table.insert(LEVEL_TIME_PRESET, "HISTORY_WELL_RESTED") end

local LEVEL_PRESETS = {
  { label = "HISTORY_PRESET_CORE", columns = { "HISTORY_TIME", "HISTORY_XP_RATE", "HISTORY_PVE", "HISTORY_DEATHS",
    "HISTORY_QUESTS", "HISTORY_GOLD" } },
  { label = "HISTORY_PRESET_KILLS", columns = { "HISTORY_TIME", "HISTORY_PVE", "HISTORY_KILL_RATE",
    "HISTORY_ITEMS_LOOTED", "HISTORY_ITEM_RATE", "HISTORY_PVP", "HISTORY_HONOR", "HISTORY_CRITS" } },
  { label = "HISTORY_PRESET_TIME", columns = LEVEL_TIME_PRESET },
  { label = "HISTORY_PRESET_XP", columns = { "HISTORY_XP", "HISTORY_XP_KILLS", "HISTORY_XP_QUESTS",
    "HISTORY_XP_EXPLORE", "HISTORY_XP_GATHER", "HISTORY_XP_WORLD", "HISTORY_XP_DUNGEON", "HISTORY_XP_RAID",
    "HISTORY_XP_BATTLEGROUND" } },
}

local function sessionStartColumn()
  return { header = "HISTORY_START", width = 80, value = function(r) return dateTime(L.DATE_FORMAT, r.startedAt) end,
    sort = function(r) return r.startedAt end }
end

-- Angezeigt "5-6", sortiert nach Start- und dann End-Level als Zahl
local function levelRangeColumn(width)
  return { header = "HISTORY_LEVEL", width = width, value = levelRange,
    sort = function(r) return r.startLevel and (r.startLevel + (r.endLevel or r.startLevel) / 1000) end }
end

-- Wie bei den Level: eine Tabelle, Vorlagen Kern und Kills & Items
local SESSION_COLUMNS = {
  sessionStartColumn(),
  durationColumn(64),
  levelRangeColumn(48),
  xpRateColumn(60),
  counterColumn("HISTORY_PVE", Stats.PVE_KILLS, 52),
  counterColumn("HISTORY_DEATHS", Stats.DEATHS, 52),
  counterColumn("HISTORY_QUESTS", Stats.QUESTS, 52),
  goldColumn(64),
  perHourColumn("HISTORY_KILL_RATE", Stats.PVE_KILLS, 60),
  counterColumn("HISTORY_ITEMS_LOOTED", Stats.ITEMS_LOOTED, 60),
  perHourColumn("HISTORY_ITEM_RATE", Stats.ITEMS_LOOTED, 60),
  moneyColumn("HISTORY_LOOT_VALUE", Stats.LOOT_VALUE, 64),
  counterColumn("HISTORY_PVP", Stats.PVP_KILLS, 60),
  counterColumn("HISTORY_HONOR", Stats.HONOR_GAINED, 60),
  critsColumn(52),
}

local SESSION_PRESETS = {
  { label = "HISTORY_PRESET_CORE", columns = { "HISTORY_TIME", "HISTORY_LEVEL", "HISTORY_XP_RATE", "HISTORY_PVE",
    "HISTORY_DEATHS", "HISTORY_QUESTS", "HISTORY_GOLD" } },
  { label = "HISTORY_PRESET_KILLS", columns = { "HISTORY_TIME", "HISTORY_LEVEL", "HISTORY_PVE", "HISTORY_KILL_RATE",
    "HISTORY_ITEMS_LOOTED", "HISTORY_ITEM_RATE", "HISTORY_LOOT_VALUE", "HISTORY_PVP", "HISTORY_HONOR",
    "HISTORY_CRITS" } },
}

local MILESTONE_COLUMNS = {
  { header = "HISTORY_REACHED_LEVEL", width = 60, value = function(r) return r.reachedLevel end },
  { header = "HISTORY_REACHED", width = 100, value = function(r) return dateTime(L.DATE_FORMAT, r.reachedAt) end,
    sort = function(r) return r.reachedAt end },
  { header = "HISTORY_TOTAL_PLAYED", width = 90, value = function(r)
      return r.totalPlayed and Format.Duration(r.totalPlayed) or "?"
    end, sort = function(r) return r.totalPlayed end },
  { header = "HISTORY_LEVEL_DURATION", width = 80, value = function(r)
      return r.seconds and Format.Duration(r.seconds) or "?"
    end, sort = function(r) return r.seconds end },
}

-- Art eines Kills: PvP, sonst die Einstufung des Gegners (Elite, Rare, ...) oder PvE
local KIND_BY_CLASSIFICATION = {
  elite = "KIND_ELITE",
  rare = "KIND_RARE",
  rareelite = "KIND_RARE_ELITE",
  worldboss = "KIND_BOSS",
}

local function killKind(r)
  if r.kind == Journal.PVP then return L.KIND_PVP end
  local key = KIND_BY_CLASSIFICATION[r.classification]
  return key and L[key] or L.KIND_PVE
end

local KILL_COLUMNS = {
  whenColumn(100),
  { header = "HISTORY_NAME", width = 108, align = LEFT, value = function(r) return r.name or L.UNKNOWN_NAME end },
  { header = "HISTORY_KIND", width = 72, value = killKind },  -- "Rare-Elite" braucht Platz
  levelColumn(40),
  zoneColumn(126),
}

local DEATH_COLUMNS = {
  whenColumn(100),
  { header = "HISTORY_CAUSE", width = 130, align = LEFT, value = History.DeathCauseText },
  levelColumn(40),
  zoneColumn(100),
  { header = "HISTORY_PLACE", width = 60, value = function(r) return ns.DeathPlace.CoordinatesText(r) or "-" end },
  { header = "HISTORY_LAST_WORDS", width = 110, align = LEFT, value = function(r) return r.lastWords or "" end },
}

local QUEST_COLUMNS = {
  whenColumn(100),
  { header = "HISTORY_QUEST", width = 180, align = LEFT, value = function(r) return r.name or L.UNKNOWN_NAME end },
  { header = "HISTORY_XP", width = 60, value = function(r) return r.xp and Format.Number(r.xp) or "-" end,
    sort = function(r) return r.xp end },
  { header = "HISTORY_GOLD", width = 60, value = function(r) return r.money and Format.Gold(r.money) or "-" end,
    sort = function(r) return r.money end },
  levelColumn(40),
  zoneColumn(86),
}

-- Stammdaten der Instanz eines Laufs (InstanceInfo); Läufe vor Roadmap 460 haben keine Karten-ID
local function instanceInfo(r)
  return ns.InstanceInfo.Get(r.mapID, r.difficultyID)
end

-- Zuerst die Kernwerte (Standard-Spalten), Größe und Reset der Instanz dahinter
local INSTANCE_COLUMNS = {
  whenColumn(100),
  { header = "HISTORY_INSTANCE", width = 100, align = LEFT, value = function(r) return r.name or "" end },
  durationColumn(60),
  { header = "HISTORY_XP", width = 60, value = function(r) return Format.Number(r.xp or 0) end,
    sort = function(r) return r.xp end },
  xpRateColumn(50),
  counterColumn("HISTORY_KILLS", "kills", 50),
  counterColumn("HISTORY_DEATHS", "deaths", 40),
  -- Bosse "x/y" (InstanceBosses.lua); Symbole und Zeit bis zum Kill je Boss im Tooltip der Zeile (InstanceRuns.lua)
  { header = "HISTORY_BOSSES", width = 45, value = function(r) return ns.InstanceBosses.ProgressText(r) or "-" end,
    sort = function(r) return select(2, ns.InstanceBosses.Killed(r)) end },
  levelColumn(40),
  counterColumn("HISTORY_REPUTATION", "reputation", 40),
  { header = "HISTORY_INSTANCE_SIZE", width = 40, value = function(r)
      local info = instanceInfo(r)
      return info and info.players or "-"
    end, sort = function(r)
      local info = instanceInfo(r)
      return info and info.players
    end },
  { header = "HISTORY_INSTANCE_RESET", width = 70, value = function(r)
      local info = instanceInfo(r)
      return info and ns.InstanceInfo.ResetText(info.resetDays) or "-"
    end, sort = function(r)
      local info = instanceInfo(r)
      return info and info.resetDays
    end },
}
local INSTANCE_DEFAULT_COLUMNS = { "HISTORY_INSTANCE", "HISTORY_TIME", "HISTORY_XP", "HISTORY_XP_RATE", "HISTORY_KILLS",
  "HISTORY_DEATHS", "HISTORY_BOSSES", "HISTORY_LEVEL" }

-- Verkaufswert der Beute: beim Erbeuten gemerkt, sonst jetzt aus dem Client (Item inzwischen geladen)
local function lootValue(r)
  local each = r.value or (r.link and ns.Items.GetSellPrice(r.link))
  return each and each * (r.quantity or 1) or nil
end

local LOOT_COLUMNS = {
  whenColumn(100),
  { header = "HISTORY_ITEM", width = 180, align = LEFT, value = function(r) return r.link or r.name or "" end },
  { header = "HISTORY_QUANTITY", width = 40, value = function(r) return r.quantity or 1 end },
  { header = "HISTORY_SELL_VALUE", width = 90, value = function(r)
      local total = lootValue(r)
      return total and Format.PlainMoney(total) or "-"
    end, sort = function(r) return lootValue(r) end },
  { header = "HISTORY_SOURCE", width = 130, align = LEFT, value = function(r) return r.source or "-" end },
  -- Gewonnener Wurf (lootRollJournal): Symbol der Wahl und Zahl
  { header = "HISTORY_ROLL", width = 50, value = function(r)
      if not r.rollChoice then return "-" end
      return ns.LootRollDisplay.IconText(r.rollChoice, 12) .. " " .. (r.roll or "")
    end, sort = function(r) return r.roll end },
  levelColumn(40),
}

-- Würfe (RollLog.lua): wer was bekommen hat; Gewinner in Klassenfarbe, Wahl als Symbol wie am Würfelfenster
local function rollChoiceText(choice, roll)
  if not choice then return "-" end
  return ns.LootRollDisplay.IconText(choice, 12) .. (roll and (" " .. roll) or "")
end

local function rollWinnerText(r)
  if r.allPassed then return L.HISTORY_ROLL_ALL_PASSED end
  if not r.winner then return L.HISTORY_ROLL_UNKNOWN end
  return ns.LootRollReport.ClassColoredName(r.winnerClass, r.winner)
end

local function rollPlaceText(r)
  if not r.instance then return r.zone or "" end
  return r.difficulty and string.format(L.HISTORY_ROLL_PLACE, r.instance, r.difficulty) or r.instance
end

local ROLL_COLUMNS = {
  whenColumn(100),
  { header = "HISTORY_ITEM", tip = "HISTORY_ROLL_ITEM_TIP", width = 170, align = LEFT,
    value = function(r) return r.link or r.name or "" end,
    sort = function(r) return r.link and r.link:match("%[(.-)%]") or r.name end },
  { header = "HISTORY_ROLL_WINNER", width = 110, align = LEFT, value = rollWinnerText,
    sort = function(r) return r.winner or "" end },
  { header = "HISTORY_ROLL", tip = "HISTORY_ROLL_WINNER_ROLL_TIP", width = 60,
    value = function(r) return rollChoiceText(r.winnerChoice, r.winnerRoll) end,
    sort = function(r) return r.winnerRoll end },
  { header = "HISTORY_ROLL_OWN", width = 60, value = function(r) return rollChoiceText(r.ownChoice, r.ownRoll) end,
    sort = function(r) return r.ownRoll end },
  { header = "HISTORY_ROLL_PLACE_HEADER", width = 150, align = LEFT, value = rollPlaceText },
}

local NEAR_DEATH_COLUMNS = {
  whenColumn(100),
  { header = "HISTORY_LOWEST_HEALTH", width = 70, value = function(r) return (r.lowestPercent or 0) .. "%" end,
    sort = function(r) return r.lowestPercent end },
  { header = "HISTORY_CAUSE", width = 180, align = LEFT, value = History.DeathCauseText },
  levelColumn(40),
  zoneColumn(110),
}

local ZONE_COLUMNS = {
  { header = "HISTORY_ZONE", width = 160, value = function(r) return r.zone or "" end },
  durationColumn(70),
  { header = "HISTORY_XP", width = 70, value = function(r) return Format.Number(r.xp or 0) end,
    sort = function(r) return r.xp end },
  xpRateColumn(60),
  counterColumn("HISTORY_KILLS", "kills", 50),
  counterColumn("HISTORY_DEATHS", "deaths", 40),
  counterColumn("HISTORY_REPUTATION", "reputation", 50),
}

-- Ruf je Fraktion (Reputation.lua)
local REPUTATION_COLUMNS = {
  { header = "HISTORY_FACTION", width = 220, align = LEFT, value = function(r) return r.faction end },
  { header = "HISTORY_REPUTATION", width = 80, value = function(r) return Format.Number(r.amount) end,
    sort = function(r) return r.amount end },
  { header = "HISTORY_WHEN", width = 100, value = function(r) return dateTime(L.DATE_TIME_FORMAT, r.last) end,
    sort = function(r) return r.last end },
}

-- Charaktere (Alts.lua + Vergleich): eine Tabelle mit den Spalten der Twink-Übersicht ("Wer ist dran?", Reihenfolge aus
-- Alts.GetRecords) und des Vergleichs; die Vorlagen Twinks und Vergleich wählen die sichtbaren Spalten
local function lastSeenText(r)
  if r.key == ns.characterKey then return L.ALTS_ONLINE end
  local days = ns.Alts.DaysAway(r)
  if not days then return "-" end
  local text = days == 0 and L.ALTS_TODAY or string.format(L.DAYS_AGO, days)
  return ns.Alts.IsLongAway(r) and string.format(L.ALTS_LONG_AWAY_MARK, text) or text
end

local CHARACTER_COLUMNS = {
  { header = "HISTORY_CHARACTER_NAME", width = 130, value = function(r) return History.DisplayName(r.key) end },
  levelColumn(40),
  { header = "HISTORY_RESTED", width = 70, value = function(r) return ns.RestedEstimate.Text(r.key) end,
    sort = function(r) return r.rested end },
  { header = "HISTORY_GOLD", width = 80, value = function(r) return r.money and Format.Gold(r.money) or "-" end,
    sort = function(r) return r.money end },
  { header = "HISTORY_TOTAL_PLAYED", tip = "HISTORY_ALTS_PLAYED_TIP", width = 80,
    value = function(r) return r.played and Format.Duration(r.played) or "-" end, sort = function(r) return r.played end },
  { header = "HISTORY_LAST_SEEN", width = 90, value = lastSeenText, sort = function(r) return r.lastSeen end },
  { header = "HISTORY_LEVELS_DONE", width = 50, value = function(r) return r.levelsCompleted end },
  { header = "HISTORY_AVERAGE_LEVEL_TIME", width = 76, value = function(r)
      return r.averageLevelSeconds and Format.Duration(r.averageLevelSeconds) or "-"
    end, sort = function(r) return r.averageLevelSeconds end },
  { header = "HISTORY_XP_RATE", width = 52, value = function(r)
      return r.xpRate and Format.Number(r.xpRate) or "-"
    end, sort = function(r) return r.xpRate end },
  { header = "HISTORY_KILLS", width = 50, value = function(r)
      return counter(r, Stats.PVE_KILLS) + counter(r, Stats.PVP_KILLS)
    end },
  counterColumn("HISTORY_DEATHS", Stats.DEATHS, 36),
  moneyColumn("HISTORY_INCOME", Stats.MONEY_EARNED, 70),
  { header = "HISTORY_COVERAGE", width = 50, tip = "HISTORY_COVERAGE_TIP",
    value = function(r) return ns.Coverage.Text(r.coverage) end,
    sort = function(r) return r.coverage end },
}

local CHARACTER_PRESETS = {
  { label = "HISTORY_PRESET_TWINKS", columns = { "HISTORY_LEVEL", "HISTORY_RESTED", "HISTORY_GOLD",
    "HISTORY_TOTAL_PLAYED", "HISTORY_LAST_SEEN" } },
  { label = "HISTORY_PRESET_COMPARE", columns = { "HISTORY_LEVEL", "HISTORY_RESTED", "HISTORY_LEVELS_DONE",
    "HISTORY_AVERAGE_LEVEL_TIME", "HISTORY_XP_RATE", "HISTORY_KILLS", "HISTORY_DEATHS", "HISTORY_INCOME", "HISTORY_COVERAGE" } },
}

-- Zeilen der Twink-Übersicht, ergänzt um die Werte des Vergleichs desselben Charakters
local function characterRecords()
  local comparison = {}
  for _, record in ipairs(History.GetCharacterComparison()) do comparison[record.key] = record end
  local records = ns.Alts.GetRecords()
  for _, record in ipairs(records) do
    local other = comparison[record.key] or {}
    record.levelsCompleted, record.averageLevelSeconds = other.levelsCompleted, other.averageLevelSeconds
    record.xpRate, record.coverage, record.counters = other.xpRate, other.coverage, other.counters or {}
  end
  return records
end

-- Nur die Zahl der lange nicht gespielten Charaktere; die Erklärung der Ansicht steht im "?" (ALTS_HINT)
local function altsHint()
  local away = ns.Alts.LongAwayCount(ns.Alts.GetRecords())
  if away == 0 then return nil end
  return string.format(L.ALTS_LONG_AWAY_HINT, away, ns.Alts.LONG_AWAY_DAYS)
end

-- Geld nach Zeitraum (Money.lua): Einnahmen, Ausgaben, Saldo, Gold/h
local function signedGold(copper)
  return (copper >= 0 and "+" or "-") .. Format.Gold(math.abs(copper))
end

local MONEY_COLUMNS = {
  { header = "HISTORY_PERIOD", width = 140, align = LEFT, value = function(r) return L["MONEY_PERIOD_" .. r.period:upper()] end,
    sort = function(r) return r.seconds end },
  { header = "HISTORY_INCOME", width = 80, value = function(r) return Format.Gold(r.moneyIn) end,
    sort = function(r) return r.moneyIn end },
  { header = "HISTORY_SPENDING", width = 80, value = function(r) return Format.Gold(r.moneyOut) end,
    sort = function(r) return r.moneyOut end },
  { header = "HISTORY_BALANCE", width = 80, value = function(r) return signedGold(r.moneyIn - r.moneyOut) end,
    sort = function(r) return r.moneyIn - r.moneyOut end },
  { header = "HISTORY_GOLD_PER_HOUR", width = 70, value = function(r)
      local rate = ns.Money.PerHour(r.moneyIn, r.seconds)
      return rate and Format.Gold(rate) or "-"
    end, sort = function(r) return ns.Money.PerHour(r.moneyIn, r.seconds) or 0 end },
  durationColumn(70),
}

-- Summenzeile: Gold aller Charaktere (gelöschte zählen nicht, Twinks mit ihrem Stand beim letzten Logout)
local function moneyFooter(columns)
  local cells = {}
  for index = 1, #columns do cells[index] = "" end
  local total, count = ns.Money.TotalGold()
  cells[1] = string.format(L.MONEY_ALL_CHARACTERS, Format.Gold(total), count)
  return cells
end

-- Persönliche Rekorde (PersonalRecords.lua), über alle Charaktere; gelöschte Charaktere als "?"
local function recordHolder(r)
  if not r.characterKey or not History.GetCharacter(r.characterKey) then return r.characterKey and "?" or "" end
  return History.DisplayName(r.characterKey)
end

local PERSONAL_RECORD_COLUMNS = {
  { header = "HISTORY_RECORD", width = 170, align = LEFT, value = function(r) return r.label end },
  { header = "HISTORY_VALUE", width = 90, value = function(r) return r.value end, sort = function(r) return r.sortValue end },
  { header = "HISTORY_CHARACTER_NAME", width = 120, value = recordHolder },
  { header = "HISTORY_LEVEL", width = 40, value = function(r) return r.level or "" end },
  { header = "HISTORY_WHEN", width = 100, value = function(r) return dateTime(L.DATE_TIME_FORMAT, r.at) end,
    sort = function(r) return r.at end },
}

-- Vergleich: Zeilen in Klassenfarbe
local function classColor(record)
  return ns.Theme.ClassColor(record.class, WHITE)
end

-- Summenzeile für Level und Sessions: Spaltenwerte der Summe, vorne "Gesamt"
local function summaryCells(columns, records)
  local summary = History.Summarize(records)
  local cells = {}
  for i, column in ipairs(columns) do
    cells[i] = column.value(summary)
  end
  cells[1] = L.HISTORY_TOTAL
  return cells
end

-- Summenzeile für Kills und Tode: nur die Anzahl, in der ersten Spalte, die breit genug ist
-- (in den Speedrun-Tabellen ist die erste Spalte nur ein Favoriten-Stern)
local COUNT_MIN_WIDTH = 80

-- count: Anzahl der Zeilen (TableView reicht sie mit; appendOnly-Tabellen haben keine records-Liste)
local function countCells(columns, records, count)
  local cells = {}
  local target = 1
  for index, column in ipairs(columns) do
    if column.width >= COUNT_MIN_WIDTH then target = index break end
  end
  for index = 1, target - 1 do cells[index] = "" end
  cells[target] = string.format(L.HISTORY_COUNT, count or #records)
  return cells
end

HistoryTables.ClassColor = classColor
HistoryTables.CountCells = countCells
HistoryTables.PERSONAL_RECORD_COLUMNS = PERSONAL_RECORD_COLUMNS  -- Ansicht in SpeedrunViews.lua (Speedrun & Rekorde)

-- Schlachtfeld-Partien (BattlegroundHistory.lua): fehlende Werte als "-"
local function optionalColumn(header, field, width)
  return { header = header, width = width, value = function(r)
    return r[field] and Format.Number(r[field]) or "-"
  end, sort = function(r) return r[field] end }
end

local function matchResultText(result)
  if result == "win" then return ns.Theme.Hex("good") .. L.HISTORY_BG_WIN .. "|r" end
  if result == "loss" then return ns.Theme.Hex("bad") .. L.HISTORY_BG_LOSS .. "|r" end
  return "-"
end

local BATTLEGROUND_COLUMNS = {
  whenColumn(110),
  { header = "HISTORY_BG_MAP", width = 170, align = LEFT, value = function(r) return r.map or "-" end },
  { header = "HISTORY_FACTION", width = 70, value = function(r)
    return r.faction and (r.faction == "Horde" and L.THEME_HORDE or L.THEME_ALLIANCE) or "-"
  end },
  { header = "HISTORY_BG_RESULT", width = 80, value = function(r) return matchResultText(r.result) end,
    sort = function(r) return r.result end },
  { header = "HISTORY_BG_DURATION", width = 60, value = function(r)
    return r.duration and Format.Duration(r.duration) or "-"
  end, sort = function(r) return r.duration end },
  optionalColumn("BG_COL_KB", "kb", 40),
  optionalColumn("HISTORY_DEATHS", "deaths", 40),
  optionalColumn("HISTORY_BG_HK", "hk", 40),
  optionalColumn("HISTORY_HONOR", "honor", 55),
  optionalColumn("BG_COL_DAMAGE", "damage", 70),
  optionalColumn("BG_COL_HEALING", "healing", 70),
  optionalColumn("HISTORY_BG_MARKS", "marks", 50),
  optionalColumn("HISTORY_REPUTATION", "rep", 50),
}

-- Neueste Partie zuerst (Kopie: die gespeicherte Liste bleibt unverändert)
local function battlegroundRecords(characterKey)
  local list = ns.BattlegroundHistory.GetAll(characterKey)
  local records = {}
  for index = #list, 1, -1 do table.insert(records, list[index]) end
  return records
end

-- Summenzeile: Partien, Siege und Siegquote der gefilterten Zeilen, in der Schlachtfeld-Spalte
local function battlegroundFooter(columns, records)
  local cells = {}
  for index = 1, #columns do cells[index] = "" end
  local wins, decided = 0, 0
  for _, record in ipairs(records) do
    if record.result ~= "unknown" then decided = decided + 1 end
    if record.result == "win" then wins = wins + 1 end
  end
  cells[2] = string.format(L.HISTORY_BG_FOOTER, #records, wins, decided > 0 and math.floor(wins * 100 / decided + 0.5) or 0)
  return cells
end

local BATTLEGROUND_SUMMARY_COLUMNS = {
  { header = "HISTORY_BG_MAP", width = 200, align = LEFT, value = function(r) return r.map end },
  { header = "HISTORY_BG_MATCHES", width = 80, value = function(r) return r.matches end },
  { header = "HISTORY_BG_WIN_RATE", width = 90, value = function(r)
    return r.winRate and string.format("%d%%", math.floor(r.winRate * 100 + 0.5)) or "-"
  end, sort = function(r) return r.winRate end },
  { header = "HISTORY_BG_STREAK", width = 80, value = function(r)
    if r.streak == 0 then return "-" end
    return (r.streak > 0 and ns.Theme.Hex("good") or ns.Theme.Hex("bad")) .. string.format("%+d", r.streak) .. "|r"
  end, sort = function(r) return r.streak end },
  { header = "HISTORY_BG_HONOR_PER_HOUR", width = 90, value = function(r)
    return r.honorPerHour and Format.Number(r.honorPerHour) or "-"
  end, sort = function(r) return r.honorPerHour end },
  { header = "HISTORY_REPUTATION", width = 70, value = function(r)
    return r.rep > 0 and Format.Number(r.rep) or "-"
  end, sort = function(r) return r.rep end },
}

-- Hauptreiter (Reihenfolge: HistoryWindow.TAB_ORDER); Auswertung = Einzeltabellen und Quest-Auswertungen
HistoryTables.LEVELS = "HISTORY_GROUP_LEVELS"
HistoryTables.SESSIONS = "HISTORY_GROUP_SESSIONS"
HistoryTables.JOURNAL = "HISTORY_GROUP_JOURNAL"
HistoryTables.ANALYSIS = "HISTORY_GROUP_ANALYSIS"
local LEVELS, SESSIONS, JOURNAL, ANALYSIS = HistoryTables.LEVELS, HistoryTables.SESSIONS, HistoryTables.JOURNAL,
  HistoryTables.ANALYSIS

local function addTable(tab, group, columns, records, footer, hint, rowLink, rowTooltip)
  ns.HistoryWindow.AddView(TableView.Create({
    tab = tab, group = group, columns = columns, records = records, footer = footer, hint = hint, rowLink = rowLink,
    rowTooltip = rowTooltip,
  }))
end

-- Tabelle über ein Journal-Log (älteste zuerst, wächst nur hinten): neu sortiert nur bei geändertem Stand dieses Logs,
-- neue Einträge werden einsortiert statt alles neu zu sortieren (TableView appendOnly)
local function addJournalTable(tab, columns, logName, rowLink, empty)
  ns.HistoryWindow.AddView(TableView.Create({
    tab = tab, group = JOURNAL, columns = columns, footer = countCells, rowLink = rowLink, empty = empty,
    records = function(characterKey) return Journal.GetEntries(characterKey, logName) end,
    appendOnly = true,
    revision = Journal.RevisionOf(logName),
    edits = function() return Journal.EditRevision(logName) end,
  }))
end

-- Spiel-Links für den Tooltip einer Zeile: Gegenstand aus dem gespeicherten Link (ältere Einträge haben nur den
-- Namen), Quest als "quest:ID:Level" wie in Chat-Links (Classic leitet sie ebenfalls an SetHyperlink, ItemRef.lua);
-- Level ist die Stufe beim Abgeben, weil die Queststufe nicht im Journal steht
local function itemLink(record)
  return type(record.link) == "string" and record.link:match("|H(item:[^|]+)|h") or nil
end

local function questLink(record)
  if type(record.questID) ~= "number" then return nil end
  return string.format("quest:%d:%d", record.questID, record.level or -1)
end


-- Hinweis zu Teil-Level ("*") nur, wenn der Charakter welche hat; sonst keiner
local function partialHint(characterKey)
  for _, record in ipairs(History.GetLevelRecords(characterKey)) do
    if record.partial then return L.LEVELS_PARTIAL_HINT end
  end
  return nil
end

ns.HistoryWindow.AddView(TableView.Create({
  tab = "HISTORY_TAB_LEVELS", group = LEVELS, columns = LEVEL_COLUMNS, presets = LEVEL_PRESETS,
  records = History.GetLevelRecords, footer = summaryCells, hint = partialHint,
}))
addTable("HISTORY_TAB_TIMELINE", LEVELS, MILESTONE_COLUMNS, History.GetMilestones, countCells)
ns.HistoryWindow.AddView(TableView.Create({
  tab = "HISTORY_TAB_SESSIONS", group = SESSIONS, columns = SESSION_COLUMNS, presets = SESSION_PRESETS,
  records = History.GetSessionRecords, footer = summaryCells,
}))
addJournalTable("HISTORY_TAB_KILLS", KILL_COLUMNS, "killLog")
addJournalTable("HISTORY_TAB_DEATHS", DEATH_COLUMNS, "deathLog")
addJournalTable("HISTORY_TAB_QUESTS", QUEST_COLUMNS, "questLog", questLink)
addJournalTable("HISTORY_TAB_LOOT", LOOT_COLUMNS, "lootLog", itemLink)
addJournalTable("HISTORY_TAB_ROLLS", ROLL_COLUMNS, "rollLog", itemLink, "HISTORY_ROLLS_EMPTY")
-- Instanzen: Zeilenklick und Knopf öffnen das Fenster Dungeon- und Raid-Runs (UI/InstanceRunWindow.lua)
ns.HistoryWindow.AddView(TableView.Create({
  tab = "HISTORY_TAB_INSTANCES", group = JOURNAL, columns = INSTANCE_COLUMNS, records = History.GetInstanceLog,
  defaultColumns = INSTANCE_DEFAULT_COLUMNS,
  footer = summaryCells, rowTooltip = ns.InstanceRuns.TooltipLines,
  onRowClick = function(record)
    ns.InstanceRunWindow.Show(ns.HistoryWindow.SelectedCharacter(), record.time)
  end,
  buttons = { { label = "DUNGEON_RUNS_OPEN", onClick = function()
    ns.InstanceRunWindow.Show(ns.HistoryWindow.SelectedCharacter())
  end } },
}))
addTable("HISTORY_TAB_BATTLEGROUNDS", JOURNAL, BATTLEGROUND_COLUMNS, battlegroundRecords, battlegroundFooter)
-- Beinahe-Tode nur, wo der Client das Leben lesbar macht (Retail/Forever: geheim, die Liste bliebe immer leer)
if ns.NearDeath.IsAvailable() then
  addJournalTable("HISTORY_TAB_NEAR_DEATHS", NEAR_DEATH_COLUMNS, "nearDeathLog")
end
addTable("HISTORY_TAB_ZONES", ANALYSIS, ZONE_COLUMNS, ns.Zones.GetRecords, summaryCells)
addTable("HISTORY_TAB_BG_SUMMARY", ANALYSIS, BATTLEGROUND_SUMMARY_COLUMNS, ns.BattlegroundHistory.Summaries, countCells)
addTable("HISTORY_TAB_REPUTATION", ANALYSIS, REPUTATION_COLUMNS, ns.Reputation.GetRecords, countCells)
ns.HistoryWindow.AddView(TableView.Create({
  tab = "HISTORY_TAB_MONEY", group = ANALYSIS, columns = MONEY_COLUMNS, records = ns.Money.GetPeriodRecords,
  footer = moneyFooter, help = "MONEY_HINT",
}))

-- Charaktere gelten für alle Charaktere, die Charakter-Auswahl spielt hier keine Rolle
ns.HistoryWindow.AddView(TableView.Create({
  tab = "HISTORY_TAB_CHARACTERS",
  allCharacters = true,
  columns = CHARACTER_COLUMNS,
  presets = CHARACTER_PRESETS,
  records = characterRecords,
  footer = countCells,
  help = "ALTS_HINT",
  hint = altsHint,
  rowColor = classColor,
}))
