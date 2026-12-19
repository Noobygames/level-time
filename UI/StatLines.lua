-- Stats im Fenster. Einzige Stelle, an der festgelegt wird, welche Stats es gibt:
-- TimerWindow zeigt die Zeilen (rows) als Tabelle an, Options baut aus setting/label die Schalter.
-- Eintrag: setting = Schalter in ns.db (Default in Database.lua), label = Locale-Key des Schalters,
-- rows = feste Liste von Zeilen mit label (Locale-Key) und value(scope) -> Text für den Bereich.
-- sample (optional, sonst aus der Wert-Art) = Funktion -> breitester üblicher Wert, für den das Fenster Platz hält.
-- available (optional) = Funktion; false, wenn der Client den Wert nicht liefern kann (Zeile und
-- Schalter entfallen dann).
-- detail (optional, an einer Zeile) = true: Einzelwert einer mehrzeiligen Stat, nur mit der Einstellung statDetails als
-- Zeile (sonst steht er im Tooltip der ersten Zeile).
-- pvp (optional) = true: PvP-Wert, im Hauptfenster in Dungeons und Schlachtzügen ausgeblendet (WindowModel).
local _, ns = ...

ns.RegisterDefaults({
  settings = {
    showXpRate = true,
    showXpGained = true,
    showLevelEta = true,
    showMaxLevelEta = false,
  },
})
local Format = ns.Format
local Stats = ns.Stats
local Experience = ns.Experience
local DeathCounter = ns.DeathCounter

local NO_VALUE = Format.NO_VALUE
-- Tode rot (Theme-Farbe bad), damit sie (z.B. im Stream) auffallen (Einstellung highlightDeaths)
local PENDING = Format.PENDING  -- noch nicht aussagekräftig (z.B. /played hat noch nicht geantwortet)

-- Breitester üblicher Wert je Art (row.sample, Text im aktuellen Format): das Hauptfenster reserviert dafür Platz,
-- damit Breite und Info-Leiste nicht mit den Werten springen (0g -> 100g). Freitexte (Ziel, Instanz, Splits) haben keins.
local SAMPLE_COUNT = 999900                   -- "999.9k"
local SAMPLE_COPPER = 9999999                 -- 999g 99s 99c
local SAMPLE_SECONDS = 99 * 3600 + 59 * 60    -- "99h 59m"
local SAMPLE_PERCENT = "100%"
local function withPercent(text) return string.format("%s (%s)", text, SAMPLE_PERCENT) end
local Sample = {
  count = function() return Format.Number(SAMPLE_COUNT) end,
  ratio = function() return string.format("%.1f", SAMPLE_COUNT / 1000) end,
  money = function() return Format.SignedMoney(-SAMPLE_COPPER) end,
  duration = function() return Format.Duration(SAMPLE_SECONDS) end,
  percent = function() return SAMPLE_PERCENT end,
  countShare = function() return withPercent(Format.Number(SAMPLE_COUNT)) end,
  durationShare = function() return withPercent(Format.Duration(SAMPLE_SECONDS)) end,
  deaths = function() return string.format(ns.L.DEATHS_WITH_DEAD_TIME, 99, Format.Duration(SAMPLE_SECONDS)) end,
}
local samples = {}  -- Wertfunktion -> Beispiel; am Ende in die Zeilen übernommen

local function sampled(sample, value)
  samples[value] = sample
  return value
end

local function counter(name)
  return sampled(Sample.count, function(scope) return tostring(Stats.Get(scope, name)) end)
end

-- Abweichung nach Wert (Einstellung valueColors, Roadmap 361): über dem Vergleichswert besser, darunter schlechter, dazwischen
-- (VALUE_TOLERANCE) ohne Marke. Die Marke steht hinter dem Wert wie bei den Dungeon-Fenstern (RunDelta: blau = besser mit
-- Pfeil nach oben, orange = schlechter mit Pfeil nach unten), z.B. "1.234 (Pfeil) 9 %"; Farbe nie allein.
local VALUE_TOLERANCE = 0.1
local function compared(text, value, reference)
  if not ns.db.valueColors or not value or not reference or reference <= 0 then return text end
  local ratio = value / reference
  if math.abs(ratio - 1) < VALUE_TOLERANCE then return text end
  local percent = math.floor(math.abs(ratio - 1) * 100 + 0.5)
  -- RunDelta: negativer Abstand = besser (schneller)
  return text .. " " .. ns.RunDelta.Decorate(ratio > 1 and -1 or 1, percent .. " %")
end

-- XP/h des Bereichs, gefärbt gegen den Schnitt der letzten Level
local function xpRate(scope)
  if not Experience.IsLeveling() then return NO_VALUE end
  local rate = Experience.GetRatePerHour(scope)
  if not rate then return PENDING end
  return compared(Format.Number(rate), rate, ns.db.valueColors and ns.Forecast.AverageLevelXpRate() or nil)
end

-- Anzahl je Stunde im Bereich (Kills, Gegenstände), über dieselbe Spielzeit wie XP/h (ohne AFK/Leerlauf, wenn eingestellt)
local function perHour(counterName)
  return sampled(Sample.count, function(scope)
    local rate = Experience.CountRate(Stats.Get(scope, counterName), Experience.ScopeRateSeconds(scope))
    return rate and Format.Number(rate) or PENDING
  end)
end

-- Unabhängig vom Bereich: Rate der letzten Minuten
-- gefärbt gegen die XP/h des laufenden Levels (schneller oder langsamer als bisher in diesem Level)
local function recentXpRate()
  if not Experience.IsLeveling() then return NO_VALUE end
  local rate = ns.RecentXpRate.Get()
  if not rate then return PENDING end
  return compared(Format.Number(rate), rate, ns.db.valueColors and Experience.GetRatePerHour(Stats.LEVEL) or nil)
end

-- Unabhängig vom Bereich: Summe bzw. hochgerechnete Rate eines Zählers in den letzten 15 Minuten (RecentCounts.lua)
local function recentCount(counterName)
  return sampled(Sample.count, function() return Format.Number(ns.RecentCounts.Count(counterName)) end)
end

local function recentRate(counterName)
  return sampled(Sample.count, function()
    local rate = ns.RecentCounts.Rate(counterName)
    return rate and Format.Number(rate) or PENDING
  end)
end

-- "~38": Kills bzw. Quests bis zum Level-Up beim Durchschnitt des Levels
local function countToLevel(xpCounter, countCounter)
  return sampled(Sample.count, function()
    if not Experience.IsLeveling() then return NO_VALUE end
    local count = Experience.CountToLevel(xpCounter, countCounter)
    return count and ("~" .. count) or NO_VALUE
  end)
end

-- Questlog-XP (QuestLogXp.lua): fertige und offene Quests, und ob die Abgabe für das Level-Up reicht

local function questLogXp(index)
  return sampled(Sample.count, function()
    if not Experience.IsLeveling() then return NO_VALUE end
    local values = { ns.QuestLogXp.Get() }
    return Format.Number(values[index])
  end)
end

local function questTurnInLevelUp()
  if not Experience.IsLeveling() then return NO_VALUE end
  local missing = ns.QuestLogXp.MissingAfterTurnIn()
  if missing <= 0 then
    return ns.Theme.Hex("good") .. string.format(ns.L.QUEST_XP_LEVEL_UP_YES, Format.Number(-missing)) .. "|r"
  end
  return string.format(ns.L.QUEST_XP_LEVEL_UP_NO, Format.Number(missing))
end

local function timeToLevel(scope)
  if not Experience.IsLeveling() then return NO_VALUE end
  local seconds = Experience.GetSecondsToLevel(scope)
  return seconds and Format.Duration(seconds) or PENDING
end

-- Prognose ist unabhängig vom Bereich (Level/Session)
local function timeToMaxLevel()
  if not Experience.IsLeveling() then return NO_VALUE end
  local seconds = ns.Forecast.SecondsToMaxLevel()
  return seconds and Format.Duration(seconds) or PENDING
end

local function deaths(scope)
  local count = Stats.Get(scope, Stats.DEATHS)
  local deadSeconds = DeathCounter.GetDeadSeconds(scope)
  local text = tostring(count)
  if deadSeconds >= 1 then
    text = string.format(ns.L.DEATHS_WITH_DEAD_TIME, count, Format.Duration(deadSeconds))  -- "2 (6m 38s tot)"
  end
  if count > 0 and ns.db.highlightDeaths then
    text = ns.Theme.Hex("bad") .. text .. "|r"
  end
  return text
end

-- Session-Ziel: "Level 30: 45 %, 1h 20m" bzw. "Level 30 erreicht"
local function goalText()
  local goal = ns.Goal.Get()
  if not goal then return NO_VALUE end
  if goal.reached then return string.format(ns.L.GOAL_DONE, goal.level) end
  local seconds = ns.Goal.GetSecondsLeft()
  return string.format(ns.L.GOAL_PROGRESS, goal.level, Format.Percent(ns.Goal.GetProgress(), 1),
    seconds and Format.Duration(seconds) or PENDING)
end

-- Unabhängig vom Bereich: seit dem letzten Tod des Charakters
local function timeWithoutDeath()
  local seconds = DeathCounter.GetSecondsSinceDeath()
  return seconds and Format.Duration(seconds) or NO_VALUE
end

local function killsPerDeath(scope)
  local ratio = DeathCounter.GetKillsPerDeath(scope)
  return ratio and string.format("%.1f", ratio) or NO_VALUE
end

-- Anteil einer XP-Quelle (Schlüssel von Experience.GetSources: kills, quests, explore, gather, other)
local function xpShare(source)
  return sampled(Sample.percent, function(scope)
    local sources = Experience.GetSources(scope)
    if sources.total <= 0 then return NO_VALUE end
    return Format.Percent(sources[source], sources.total)
  end)
end

-- Hauptquelle der XP des Bereichs: "Kills (80%)"; die Aufteilung steht im Zeilen-Tooltip (und mit statDetails als Zeilen)
local XP_SOURCE_ROWS = { kills = "ROW_XP_KILLS", quests = "ROW_XP_QUESTS", explore = "ROW_XP_EXPLORE",
  gather = "ROW_XP_GATHER", other = "ROW_XP_OTHER" }
local XP_SOURCE_ORDER = { "kills", "quests", "explore", "gather", "other" }
local function xpMainSource(scope)
  local sources = Experience.GetSources(scope)
  if sources.total <= 0 then return NO_VALUE end
  local best = XP_SOURCE_ORDER[1]
  for _, source in ipairs(XP_SOURCE_ORDER) do
    if sources[source] > sources[best] then best = source end
  end
  local key = XP_SOURCE_ROWS[best]
  return string.format("%s (%s)", ns.WindowModel.ShortLabel(key), Format.Percent(sources[best], sources.total))
end
samples[xpMainSource] = function() return string.format("%s (%s)", ns.WindowModel.ShortLabel("ROW_XP_QUESTS"), SAMPLE_PERCENT) end

-- Anteil der XP an einem Ort (Zähler aus XpSources.lua) an der XP des Bereichs
local function xpContextShare(counterName)
  return sampled(Sample.percent, function(scope)
    local total = Stats.GetXp(scope)
    if total <= 0 then return NO_VALUE end
    return Format.Percent(math.min(total, Stats.Get(scope, counterName)), total)
  end)
end

local function restedXp(scope)
  local rested = Stats.Get(scope, Stats.XP_RESTED)
  return string.format("%s (%s)", Format.Number(rested), Format.Percent(rested, Stats.GetXp(scope)))
end

-- Zeitaufteilung: "1h 20m (35%)" bezogen auf die Spielzeit des Bereichs
local function timeShare(getSeconds)
  return sampled(Sample.durationShare, function(scope)
    local seconds = getSeconds(scope)
    if not seconds then return PENDING end
    return string.format("%s (%s)", Format.Duration(seconds), Format.Percent(seconds, Stats.GetSeconds(scope) or 0))
  end)
end

local function timePart(counterName)
  return timeShare(function(scope) return ns.TimeBreakdown.GetSeconds(scope, counterName) end)
end

-- Aktive Zeit ohne den Buff (Roadmap 485)
local function withoutBuff(counterName)
  return timeShare(function(scope) return ns.TimeBreakdown.WithoutBuff(scope, counterName) end)
end

-- Noch verfügbare Erholt-XP, Anteil am aktuellen Level (bis 150 %); unabhängig vom Bereich
local function restedLeft()
  if not Experience.IsLeveling() then return NO_VALUE end
  local rested = GetXPExhaustion() or 0
  return string.format("%s (%s)", Format.Number(rested), Format.Percent(rested, UnitXPMax("player")))
end

local function money(counterName)
  return sampled(Sample.money, function(scope) return Format.Money(Stats.Get(scope, counterName)) end)
end

-- Gold-Bilanz: Einnahmen minus alle Ausgaben; Tooltip nennt beide Summen
local function moneyBalance(scope)
  return Format.SignedMoney(Stats.MoneyBalance(scope))
end

local function moneyBalanceTip(scope)
  return string.format(ns.L.MONEY_TIP_INCOME, Format.Money(Stats.Get(scope, Stats.MONEY_EARNED))) .. "\n"
    .. string.format(ns.L.MONEY_TIP_SPENT, Format.Money(Stats.Spent(scope)))
end
ns.MoneyBalanceTip = moneyBalanceTip  -- auch für den Gold-Tooltip der Taschen (UI/BagMoneyTooltip.lua)

-- Summe aller Ausgaben des Bereichs
local spentTotal = sampled(Sample.money, function(scope) return Format.Money(Stats.Spent(scope)) end)

-- Ruf je Stunde im Bereich (Spielzeit wie bei XP/h)
local function reputationRate(scope)
  local rate = Experience.CalculateRate(Stats.Get(scope, Stats.REPUTATION), Experience.ScopeRateSeconds(scope))
  return rate and Format.Number(rate) or NO_VALUE
end

-- Gold je Stunde im Bereich (Einnahmen, Spielzeit wie bei XP/h ohne AFK/Leerlauf, wenn eingestellt)
local function goldPerHour(scope)
  local rate = ns.Money.PerHour(Stats.Get(scope, Stats.MONEY_EARNED), Experience.ScopeRateSeconds(scope))
  return rate and Format.Money(rate) or NO_VALUE
end

-- Gold je Stunde einschließlich Beutewert (Farm-Tracker: was die Beute beim Verkauf bringen würde)
local function farmGoldPerHour(scope)
  local total = Stats.Get(scope, Stats.MONEY_EARNED) + Stats.Get(scope, Stats.LOOT_VALUE)
  local rate = ns.Money.PerHour(total, Experience.ScopeRateSeconds(scope))
  return rate and Format.Money(rate) or NO_VALUE
end

-- Unabhängig vom Bereich: Instanzlimit "3/5, nächste in 14m" (siehe InstanceLimit.lua)
local function instanceLimit()
  local InstanceLimit = ns.InstanceLimit
  local count, limit = InstanceLimit.GetHourCount(), InstanceLimit.GetLimit()
  local wait = InstanceLimit.GetSecondsUntilNextFree()
  if not wait then return string.format(ns.L.INSTANCE_LIMIT_VALUE, count, limit) end
  return string.format(ns.L.INSTANCE_LIMIT_NEXT, count, limit, Format.Duration(wait))
end

-- Seit Mitternacht; mit Tageslimit (Classic) dazu die gleitenden 24 Stunden "4 (12/30 in 24 h)"
local function instancesToday()
  local InstanceLimit = ns.InstanceLimit
  local today, dailyLimit = InstanceLimit.GetTodayCount(), InstanceLimit.GetDailyLimit()
  if not dailyLimit then return tostring(today) end
  return string.format(ns.L.INSTANCES_TODAY_DAILY, today, InstanceLimit.GetDayCount(), dailyLimit)
end

-- Unabhängig vom Bereich: laufender Instanz-Lauf "12m 30s, 5.000 XP" (mit Bossen: ", Bosse 2/7")
local function instanceRun()
  local run = ns.Instances.GetCurrentRun()
  if not run then return NO_VALUE end
  local text = string.format(ns.L.INSTANCE_RUN_VALUE, Format.Duration(ns.Instances.GetRunSeconds(run)),
    Format.Number(ns.Instances.Summarize(run)))
  local bosses = ns.InstanceBosses.ProgressText(run)
  return bosses and (text .. ", " .. string.format(ns.L.INSTANCE_REPORT_BOSSES, bosses)) or text
end

-- Stammdaten der Instanz des laufenden Laufs "5 Spieler, Reset: Täglich, Level 15-28" (InstanceInfo)
local function instanceInfo()
  local run = ns.Instances.GetCurrentRun()
  return run and ns.InstanceInfo.Describe(run.mapID, run.difficultyID) or NO_VALUE
end

local FIT_NAMES_SHOWN = 3
-- Text je Level und Sprache (Zusatz-Text als Schlüssel) gemerkt: das Fenster fragt die Zeile bei jedem Aktualisieren ab
local fitCache = { level = nil, suffix = nil, text = nil }

local function buildInstanceFit(level)
  local list = ns.InstanceInfo.ForLevel(level)
  if #list == 0 then return NO_VALUE end
  local names = {}
  for i = 1, math.min(#list, FIT_NAMES_SHOWN) do
    local entry = list[i]
    names[i] = string.format("%s (%d-%d)", ns.InstanceInfo.MapName(entry.mapID), entry.minLevel, entry.maxLevel)
  end
  local text = table.concat(names, ", ")
  if #list > FIT_NAMES_SHOWN then text = text .. string.format(ns.L.INSTANCE_FIT_MORE, #list - FIT_NAMES_SHOWN) end
  return text
end

-- Dungeons passend zum eigenen Level "Name (15-28), ... +2"; nur Clients mit Level-Spalten
local function instanceFit()
  local level = ns.level or 0
  local suffix = ns.L.INSTANCE_FIT_MORE
  if fitCache.level ~= level or fitCache.suffix ~= suffix then
    fitCache.level, fitCache.suffix, fitCache.text = level, suffix, buildInstanceFit(level)
  end
  return fitCache.text
end

-- Gewonnene XP im Bereich (Level, Session oder Instanz-Lauf), unabhängig von der Rate
local function xpGained(scope)
  return Format.Number(Stats.GetXp(scope))
end

for sample, values in pairs({
  [Sample.count] = { xpRate, recentXpRate, reputationRate, xpGained },
  [Sample.ratio] = { killsPerDeath },
  [Sample.money] = { moneyBalance, goldPerHour, farmGoldPerHour },
  [Sample.duration] = { timeToLevel, timeToMaxLevel, timeWithoutDeath },
  [Sample.countShare] = { restedXp, restedLeft },
  [Sample.deaths] = { deaths },
}) do
  for _, value in ipairs(values) do sampled(sample, value) end
end

-- Zeile, deren Wert nicht vom Bereich abhängt (Rate der letzten Minuten, Instanzlimit, Prognosen, ...): sie zeigt ihren
-- Wert auch dann, wenn der gewählte Bereich nicht offen ist (Reiter "Instanz" ohne Lauf), statt "-"
local function globalRow(label, value)
  return { label = label, value = value, global = true }
end

-- Crits (CritCounter.lua): Anzahl (Schaden + Heilung), Quote, höchster Schadens-Crit im Bereich, Rekord des Charakters
local function crits(scope)
  return Format.Number(Stats.Get(scope, Stats.CRIT_HITS) + Stats.Get(scope, Stats.CRIT_HEALS))
end

local function critRate(scope)
  return Format.Percent(Stats.Get(scope, Stats.CRIT_HITS) + Stats.Get(scope, Stats.CRIT_HEALS),
    Stats.Get(scope, Stats.CRIT_CANDIDATES))
end

local function critMax(scope)
  local amount = Stats.Get(scope, Stats.CRIT_MAX_DAMAGE)
  return amount > 0 and Format.Number(amount) or NO_VALUE
end

local function critRecord()
  return ns.CritCounter.RecordText("damage") or NO_VALUE
end

-- Höchster Crit und Rekord nur, wo der Client Beträge liefert (Kampflog); Forever/Retail melden sie im Kampf geheim
local critRows = {
  { label = "ROW_CRITS", value = sampled(Sample.count, crits) },
  { label = "ROW_CRIT_RATE", value = sampled(Sample.percent, critRate) },
}
if ns.CritCounter.HasAmounts() then
  table.insert(critRows, { label = "ROW_CRIT_MAX", value = sampled(Sample.count, critMax) })
  table.insert(critRows, globalRow("ROW_CRIT_RECORD", critRecord))
end

ns.STAT_LINES = {
  { setting = "showXpRate", group = "STAT_GROUP_XP", label = "STAT_XP_RATE", rows = { { label = "ROW_XP_RATE", value = xpRate } } },
  { setting = "showRecentXpRate", group = "STAT_GROUP_XP", label = "STAT_RECENT_XP_RATE",
    rows = { globalRow("ROW_RECENT_XP_RATE", recentXpRate) } },
  { setting = "showXpGained", group = "STAT_GROUP_XP", label = "STAT_XP_GAINED", rows = { { label = "ROW_XP_GAINED", value = xpGained } } },
  { setting = "showLevelEta", group = "STAT_GROUP_XP", label = "STAT_LEVEL_ETA",
    rows = { { label = "ROW_LEVEL_ETA", value = timeToLevel } } },
  { setting = "showKillsToLevel", group = "STAT_GROUP_XP", label = "STAT_KILLS_TO_LEVEL",
    rows = { globalRow("ROW_KILLS_TO_LEVEL", countToLevel(Stats.XP_KILLS, Stats.PVE_KILLS)) } },
  { setting = "showQuestsToLevel", group = "STAT_GROUP_XP", label = "STAT_QUESTS_TO_LEVEL",
    rows = { globalRow("ROW_QUESTS_TO_LEVEL", countToLevel(Stats.XP_QUESTS, Stats.QUESTS)) } },
  { setting = "showQuestLogXp", group = "STAT_GROUP_XP", label = "STAT_QUEST_LOG_XP", rows = {
    globalRow("ROW_QUEST_XP_READY", questLogXp(1)),
    globalRow("ROW_QUEST_XP_OPEN", questLogXp(2)),
    globalRow("ROW_QUEST_XP_LEVEL_UP", questTurnInLevelUp),
  } },
  { setting = "showMaxLevelEta", group = "STAT_GROUP_XP", label = "STAT_MAX_LEVEL_ETA",
    rows = { globalRow("ROW_MAX_LEVEL_ETA", timeToMaxLevel) } },
  { setting = "showSplits", group = "STAT_GROUP_PROGRESS", label = "STAT_SPLITS", rows = {
    globalRow("ROW_SPLIT_LEVEL", function() return ns.Splits.CurrentDeltaText() end),
    globalRow("ROW_SPLIT_TOTAL", function() return ns.Splits.TotalDeltaText() end),
  } },
  { setting = "showGoal", group = "STAT_GROUP_PROGRESS", label = "STAT_GOAL", rows = { globalRow("ROW_GOAL", goalText) } },
  { setting = "showPveKills", group = "STAT_GROUP_COMBAT", label = "STAT_PVE_KILLS",
    rows = { { label = "ROW_PVE_KILLS", value = counter(Stats.PVE_KILLS) } } },
  { setting = "showKillRate", group = "STAT_GROUP_COMBAT", label = "STAT_KILL_RATE",
    rows = { { label = "ROW_KILL_RATE", value = perHour(Stats.PVE_KILLS) } } },
  { setting = "showRecentKills", group = "STAT_GROUP_COMBAT", label = "STAT_RECENT_KILLS", rows = {
    globalRow("ROW_RECENT_KILLS", recentCount(Stats.PVE_KILLS)),
    globalRow("ROW_RECENT_KILL_RATE", recentRate(Stats.PVE_KILLS)),
  } },
  { setting = "showPvpKills", group = "STAT_GROUP_COMBAT", label = "STAT_PVP_KILLS", pvp = true,
    rows = { { label = "ROW_PVP_KILLS", value = counter(Stats.PVP_KILLS) } } },
  { setting = "showHonor", group = "STAT_GROUP_COMBAT", label = "STAT_HONOR", pvp = true, rows = {
    { label = "ROW_HONOR", value = counter(Stats.HONOR_GAINED) },
    { label = "ROW_HONOR_RATE", value = perHour(Stats.HONOR_GAINED) },
  } },
  { setting = "showCrits", group = "STAT_GROUP_COMBAT", label = "STAT_CRITS", rows = critRows },
  { setting = "showSpecialKills", group = "STAT_GROUP_COMBAT", label = "STAT_SPECIAL_KILLS", rows = {
    { label = "ROW_ELITE_KILLS", value = counter(Stats.ELITE_KILLS) },
    { label = "ROW_RARE_KILLS", value = counter(Stats.RARE_KILLS) },
  } },
  { setting = "showItemsLooted", group = "STAT_GROUP_LOOT", label = "STAT_ITEMS_LOOTED", rows = {
    { label = "ROW_ITEMS_LOOTED", value = function(scope) return Format.Number(Stats.Get(scope, Stats.ITEMS_LOOTED)) end },
    { label = "ROW_ITEM_RATE", value = perHour(Stats.ITEMS_LOOTED) },
  } },
  { setting = "showLootValue", group = "STAT_GROUP_LOOT", label = "STAT_LOOT_VALUE", rows = {
    { label = "ROW_LOOT_VALUE", value = money(Stats.LOOT_VALUE) },
    { label = "ROW_FARM_GOLD_PER_HOUR", value = farmGoldPerHour },
  } },
  { setting = "showRecentItems", group = "STAT_GROUP_LOOT", label = "STAT_RECENT_ITEMS", rows = {
    globalRow("ROW_RECENT_ITEMS", recentCount(Stats.ITEMS_LOOTED)),
    globalRow("ROW_RECENT_ITEM_RATE", recentRate(Stats.ITEMS_LOOTED)),
  } },
  { setting = "showDeaths", group = "STAT_GROUP_COMBAT", label = "STAT_DEATHS", rows = { { label = "ROW_DEATHS", value = deaths } } },
  { setting = "showKillsPerDeath", group = "STAT_GROUP_COMBAT", label = "STAT_KILLS_PER_DEATH",
    rows = { { label = "ROW_KILLS_PER_DEATH", value = killsPerDeath } } },
  { setting = "showNearDeaths", group = "STAT_GROUP_COMBAT", label = "STAT_NEAR_DEATHS", available = ns.NearDeath.IsAvailable,
    rows = { { label = "ROW_NEAR_DEATHS", value = counter(Stats.NEAR_DEATHS) } } },
  { setting = "showDeathless", group = "STAT_GROUP_COMBAT", label = "STAT_DEATHLESS",
    rows = { globalRow("ROW_DEATHLESS", timeWithoutDeath) } },
  { setting = "showXpSources", group = "STAT_GROUP_XP", label = "STAT_XP_SOURCES", rows = {
    { label = "ROW_XP_MAIN_SOURCE", value = xpMainSource },
    { label = "ROW_XP_KILLS", value = xpShare("kills"), detail = true },
    { label = "ROW_XP_QUESTS", value = xpShare("quests"), detail = true },
    { label = "ROW_XP_EXPLORE", value = xpShare("explore"), detail = true },
    { label = "ROW_XP_GATHER", value = xpShare("gather"), detail = true },
    { label = "ROW_XP_OTHER", value = xpShare("other"), detail = true },
  } },
  { setting = "showXpContext", group = "STAT_GROUP_XP", label = "STAT_XP_CONTEXT", rows = {
    { label = "ROW_XP_WORLD", value = xpContextShare(Stats.XP_WORLD) },
    { label = "ROW_XP_DUNGEON", value = xpContextShare(Stats.XP_DUNGEON) },
    { label = "ROW_XP_RAID", value = xpContextShare(Stats.XP_RAID) },
    { label = "ROW_XP_BATTLEGROUND", value = xpContextShare(Stats.XP_BATTLEGROUND) },
  } },
  { setting = "showRested", group = "STAT_GROUP_XP", label = "STAT_RESTED", rows = { { label = "ROW_RESTED", value = restedXp } } },
  { setting = "showRestedLeft", group = "STAT_GROUP_XP", label = "STAT_RESTED_LEFT", rows = { globalRow("ROW_RESTED_LEFT", restedLeft) } },
  { setting = "showTimeBreakdown", group = "STAT_GROUP_TIME_MONEY", label = "STAT_TIME_BREAKDOWN", rows = {
    { label = "ROW_TIME_COMBAT", value = timePart(Stats.COMBAT_SECONDS) },
    { label = "ROW_TIME_TAXI", value = timePart(Stats.TAXI_SECONDS) },
    { label = "ROW_TIME_AFK", value = timePart(Stats.AFK_SECONDS) },
    { label = "ROW_TIME_IDLE", value = timePart(Stats.IDLE_SECONDS) },
    { label = "ROW_TIME_REST", value = timeShare(function(scope) return ns.TimeBreakdown.GetRestSeconds(scope) end) },
  } },
  { setting = "showWellFedTime", group = "STAT_GROUP_TIME_MONEY", label = "STAT_WELL_FED_TIME", rows = {
    { label = "ROW_WELL_FED", value = timePart(Stats.WELL_FED_SECONDS) },
    { label = "ROW_NOT_WELL_FED", value = withoutBuff(Stats.WELL_FED_SECONDS) },
  } },
  { setting = "showWellRestedTime", group = "STAT_GROUP_TIME_MONEY", label = "STAT_WELL_RESTED_TIME",
    available = ns.Client.IsForever, rows = {
    { label = "ROW_WELL_RESTED", value = timePart(Stats.WELL_RESTED_SECONDS) },
    { label = "ROW_NOT_WELL_RESTED", value = withoutBuff(Stats.WELL_RESTED_SECONDS) },
  } },
  { setting = "showInstanceRun", group = "STAT_GROUP_INSTANCE", label = "STAT_INSTANCE_RUN",
    rows = { globalRow("ROW_INSTANCE_RUN", instanceRun) } },
  { setting = "showInstanceInfo", group = "STAT_GROUP_INSTANCE", label = "STAT_INSTANCE_INFO",
    rows = { globalRow("ROW_INSTANCE_INFO", instanceInfo) } },
  { setting = "showInstanceFit", group = "STAT_GROUP_INSTANCE", label = "STAT_INSTANCE_FIT",
    available = ns.InstanceInfo.HasLevels, rows = { globalRow("ROW_INSTANCE_FIT", instanceFit) } },
  { setting = "showInstanceLimit", group = "STAT_GROUP_INSTANCE", label = "STAT_INSTANCE_LIMIT",
    rows = { globalRow("ROW_INSTANCE_LIMIT", instanceLimit) } },
  { setting = "showInstancesToday", group = "STAT_GROUP_INSTANCE", label = "STAT_INSTANCES_TODAY",
    rows = { globalRow("ROW_INSTANCES_TODAY", instancesToday) } },
  { setting = "showQuests", group = "STAT_GROUP_TIME_MONEY", label = "STAT_QUESTS",
    rows = { { label = "ROW_QUESTS", value = counter(Stats.QUESTS) } } },
  { setting = "showMoney", group = "STAT_GROUP_TIME_MONEY", label = "STAT_MONEY", rows = {
    { label = "ROW_MONEY", value = moneyBalance, tip = moneyBalanceTip } } },
  { setting = "showSpending", group = "STAT_GROUP_TIME_MONEY", label = "STAT_SPENDING", rows = {
    { label = "ROW_SPENT_TOTAL", value = spentTotal },
    { label = "ROW_SPENT_REPAIR", value = money(Stats.SPENT_REPAIR), detail = true },
    { label = "ROW_SPENT_MERCHANT", value = money(Stats.SPENT_MERCHANT), detail = true },
    { label = "ROW_SPENT_TAXI", value = money(Stats.SPENT_TAXI), detail = true },
    { label = "ROW_SPENT_TRAINER", value = money(Stats.SPENT_TRAINER), detail = true },
    { label = "ROW_SPENT_OTHER", value = money(Stats.SPENT_OTHER), detail = true },
    { label = "ROW_JUNK_INCOME", value = money(Stats.MONEY_JUNK), detail = true },
  } },
  { setting = "showReputation", group = "STAT_GROUP_TIME_MONEY", label = "STAT_REPUTATION", rows = {
    { label = "ROW_REPUTATION", value = function(scope) return Format.Number(Stats.Get(scope, Stats.REPUTATION)) end },
    { label = "ROW_REPUTATION_RATE", value = reputationRate },
  } },
  { setting = "showIncome", group = "STAT_GROUP_TIME_MONEY", label = "STAT_INCOME", rows = {
    { label = "ROW_INCOME_TOTAL", value = money(Stats.MONEY_EARNED) },
    { label = "ROW_INCOME_LOOT", value = money(Stats.INCOME_LOOT), detail = true },
    { label = "ROW_INCOME_QUEST", value = money(Stats.INCOME_QUEST), detail = true },
    { label = "ROW_INCOME_MERCHANT", value = money(Stats.INCOME_MERCHANT), detail = true },
    { label = "ROW_INCOME_MAIL", value = money(Stats.INCOME_MAIL), detail = true },
    { label = "ROW_INCOME_AUCTION", value = money(Stats.INCOME_AUCTION), detail = true },
    { label = "ROW_INCOME_TRADE", value = money(Stats.INCOME_TRADE), detail = true },
    { label = "ROW_INCOME_OTHER", value = money(Stats.INCOME_OTHER), detail = true },
    { label = "ROW_GOLD_PER_HOUR", value = goldPerHour },
  } },
}

-- Mehrzeilige Stats: die erste Zeile ist die Zusammenfassung, ihr Tooltip nennt die Einzelwerte (detail = true)
local function detailTip(stat)
  return function(scope)
    local lines = {}
    for _, row in ipairs(stat.rows) do
      if row.detail then table.insert(lines, ns.L[row.label] .. ": " .. row.value(scope)) end
    end
    return table.concat(lines, "\n")
  end
end

for _, stat in ipairs(ns.STAT_LINES) do
  local hasDetails = false
  for _, row in ipairs(stat.rows) do
    row.sample = row.sample or samples[row.value]
    hasDetails = hasDetails or row.detail == true
  end
  if hasDetails then stat.rows[1].tip = stat.rows[1].tip or detailTip(stat) end
end

-- Gruppen für die Einstellungen: nur die Reihenfolge der Abschnitte (weicht von der Reihenfolge der Zeilen ab);
-- jede Stat-Zeile nennt ihre group. Dass jede group hier steht und jede Gruppe Zeilen hat, prüft
-- tests/stat_presets_test.lua, ebenso, dass die Voreinstellungen nur vorhandene Stat-Einstellungen nennen.
ns.STAT_GROUPS = { "STAT_GROUP_XP", "STAT_GROUP_PROGRESS", "STAT_GROUP_COMBAT", "STAT_GROUP_LOOT", "STAT_GROUP_INSTANCE",
  "STAT_GROUP_TIME_MONEY" }

-- Voreinstellungen: genau diese Zeilen sind an, alle anderen aus
ns.STAT_PRESETS = {
  { label = "PRESET_MINIMAL", settings = { "showXpRate", "showLevelEta" } },
  { label = "PRESET_LEVELING", settings = { "showXpRate", "showXpGained", "showLevelEta", "showMaxLevelEta",
    "showPveKills", "showDeaths", "showQuests", "showMoney" } },
  { label = "PRESET_DUNGEON", settings = { "showXpRate", "showXpGained", "showPveKills", "showDeaths",
    "showKillsPerDeath", "showNearDeaths", "showInstanceRun", "showInstanceLimit", "showInstancesToday" } },
  -- Farm-Runde (Wunsch auf CurseForge, Roadmap 382): Tempo der Kills und der Beute, Gold/h steht in showIncome
  { label = "PRESET_FARMING", settings = { "showPveKills", "showKillRate", "showRecentKills", "showItemsLooted",
    "showRecentItems", "showIncome", "showLootValue" } },
}

-- Der Stand vor der letzten Voreinstellung liegt in db.presetBackup (Einstellung -> an/aus, wie streamBackup im
-- Profil), damit "Rückgängig" ihn auch nach /reload wiederherstellt
function ns.ApplyStatPreset(preset)
  local on = {}
  for _, setting in ipairs(preset.settings) do on[setting] = true end
  ns.SetBatch(function(db)
    local backup = {}
    for _, stat in ipairs(ns.STAT_LINES) do
      backup[stat.setting] = db[stat.setting] and true or false
      db[stat.setting] = on[stat.setting] or false
    end
    db.presetBackup = backup
  end)
  ns.Print(string.format(ns.L.PRESET_APPLIED, ns.L[preset.label]) .. " " .. ns.L.PRESET_APPLIED_UNDO)
end

-- Voreinstellung, deren Zeilen gerade genau an sind (alle anderen aus); nil = eigene Auswahl
function ns.ActiveStatPreset(db)
  for _, preset in ipairs(ns.STAT_PRESETS) do
    local on = {}
    for _, setting in ipairs(preset.settings) do on[setting] = true end
    local matches = true
    for _, stat in ipairs(ns.STAT_LINES) do
      if (db[stat.setting] and true or false) ~= (on[stat.setting] or false) then
        matches = false
        break
      end
    end
    if matches then return preset end
  end
  return nil
end

-- Stand vor der letzten Voreinstellung wiederherstellen; false, wenn es keinen gibt
function ns.UndoStatPreset()
  local backup = ns.db.presetBackup
  if not backup then
    ns.Print(ns.L.PRESET_NOTHING_TO_UNDO)
    return false
  end
  ns.SetBatch(function(db)
    for _, stat in ipairs(ns.STAT_LINES) do
      if backup[stat.setting] ~= nil then db[stat.setting] = backup[stat.setting] end
    end
    db.presetBackup = nil
  end)
  ns.Print(ns.L.PRESET_UNDONE)
  return true
end

-- Zeile eingeschaltet und im Client verfügbar
function ns.IsStatShown(stat, db)
  return db[stat.setting] and (not stat.available or stat.available()) or false
end
