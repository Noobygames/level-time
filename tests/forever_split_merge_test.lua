-- Doppel-Eintrag zusammenführen (LT-414) verliert nichts: ohne ladbares Archiv wird abgelehnt, alle Felder wandern mit,
-- große Journale landen nach Zeit sortiert im Archiv.
local Archive, Journal = addon.JournalArchive, addon.Journal
local GUID = "Player-6937-00064C3C"
local KEY, SPLIT = "Testchar-CAMWOW EU4", "Testchar-"
local BIG = 12000  -- je Quelle: zusammen mehr als INBOX_LIMIT + INBOX_SLACK

local function kill(time, name) return { time = time, kind = "pve", name = name, level = 45, zone = "Wald", xp = 5 } end

local function archiveOf(kills)
  local dict = {}
  local codec, words = addon.RecordCodec.New(Journal.LOGS.killLog.fields), addon.RecordCodec.NewDictionary(dict)
  local lines = {}
  for i, entry in ipairs(kills) do lines[i] = codec.Encode(entry, words) end
  return { dict = dict, logs = { killLog = lines } }
end

local own, ownOld, dup, dupOld = {}, {}, {}, {}
for i = 1, BIG do
  ownOld[i], dupOld[i] = kill(2 * i - 1, "eigen"), kill(2 * i, "doppelt")
  own[i], dup[i] = kill(100000 + 2 * i - 1, "eigen"), kill(100000 + 2 * i, "doppelt")
end

LevelTimerStatsDB = { characters = {
  [KEY] = { schemaVersion = addon.Database.CHARACTER_SCHEMA_VERSION, guid = GUID, name = "Testchar", realm = "CAMWOW EU4",
    currentLevel = { level = 45, seconds = 100, xp = 10, counters = {} }, killLog = own,
    critRecord = { damage = { amount = 100, spell = "A", time = 50 } },
    reputationGains = { Sturmwind = { amount = 10, last = 100 } },
    battlegrounds = { { time = 20, map = "B" } }, customSplits = { { name = "eins", played = 10, time = 30, level = 2 } },
    sessionHistory = {}, lastDeathPlayed = 100, professionCooldowns = { alchemy = 10 },
    questStarts = { [1] = 5 }, ssfLogouts = 1 },
  [SPLIT] = { schemaVersion = addon.Database.CHARACTER_SCHEMA_VERSION, guid = GUID, name = "Testchar", realm = "",
    currentLevel = { level = 45, seconds = 40, xp = 4, counters = {}, partial = true }, killLog = dup,
    currentSession = { startedAt = 500, lastSeen = 900, seconds = 400, startLevel = 45, counters = { pveKills = 7 } },
    currentRun = { name = "Verlies", instanceType = "party", startedAt = 700, seconds = 90, level = 45,
      stats = { pveKills = 4 } },
    critRecord = { damage = { amount = 300, spell = "B", time = 60 }, heal = { amount = 5, time = 61 } },
    reputationGains = { Sturmwind = { amount = 5, last = 200 }, Dunkelbrunn = { amount = 1, last = 1 } },
    battlegrounds = { { time = 10, map = "A" } }, customSplits = { { name = "null", played = 5, time = 3, level = 1 } },
    sessionHistory = {}, levelHistory = {}, zoneStats = {}, dailyStats = {}, lastDeathPlayed = 200,
    professionCooldowns = { alchemy = 50 }, questStarts = { [2] = 6 }, ssfLogouts = 2,
    goal = { level = 50 } },
} }
LevelTimerArchiveDB = { schemaVersion = 1, characters = { [KEY] = archiveOf(ownOld), [SPLIT] = archiveOf(dupOld) } }

wow.state.realm = ""
wow.state.name = "Testchar"
wow.state.addOnsUnavailable = { [Archive.ADDON] = true }
wow.login({ level = 45, guid = GUID })
local function character() return LevelTimerStatsDB.characters[KEY] end

local before = #wow.printed
StaticPopupDialogs[addon.PopupKey("MERGE_SPLIT_ENTRY")].OnAccept(nil, KEY)
expectTrue("Chatzeile zur Ablehnung", (wow.printed[before + 1] or ""):find(addon.L.SPLIT_MERGE_NO_ARCHIVE, 1, true) ~= nil)
expect("ohne Archiv abgelehnt", addon.SplitEntry.Merge(KEY), false)
expectTrue("Quelle bleibt", LevelTimerStatsDB.splitCharacters[GUID] ~= nil)
expect("nichts addiert", character().ssfLogouts, 1)
expect("Archiv-Löschung nicht vorgemerkt", LevelTimerStatsDB.pendingArchiveOps, nil)

wow.logout()
wow.state.addOnsUnavailable = nil
wow.login({ level = 45, guid = GUID })
expect("Tooltip-Zählung vorher", addon.MobKills.Count("doppelt"), 0)
expectTrue("zusammengeführt", addon.SplitEntry.Merge(KEY))

local c = character()
expect("Crit-Rekord: der höhere", c.critRecord.damage.amount, 300)
expect("Heil-Rekord übernommen", c.critRecord.heal.amount, 5)
expect("Ruf addiert", c.reputationGains.Sturmwind.amount, 15)
expect("Ruf: letzter Zeitpunkt", c.reputationGains.Sturmwind.last, 200)
expect("neue Fraktion", c.reputationGains.Dunkelbrunn.amount, 1)
expect("Schlachtfelder nach Zeit", c.battlegrounds[1].map .. c.battlegrounds[2].map, "AB")
expect("eigene Splits nach Zeit", c.customSplits[1].name .. c.customSplits[2].name, "nulleins")
expect("Session des Doppel-Eintrags archiviert", c.sessionHistory[1] and c.sessionHistory[1].seconds, 400)
expect("offener Lauf im Journal", c.instanceLog[1] and c.instanceLog[1].name, "Verlies")
expect("Level nur teilweise erfasst", c.currentLevel.partial, true)
expect("letzter Tod", c.lastDeathPlayed, 200)
expect("Cooldown: der spätere", c.professionCooldowns.alchemy, 50)
expect("Quest-Starts vereint", c.questStarts[1] + c.questStarts[2], 11)
expect("SSF-Logouts addiert", c.ssfLogouts, 3)
expect("Ziel übernommen", c.goal and c.goal.level, 50)
expect("Doppel-Eintrag weg", LevelTimerStatsDB.splitCharacters[GUID], nil)
expect("sein Archiv weg", LevelTimerArchiveDB.characters[SPLIT], nil)

local function checkKills(label, count)
  local all = Journal.GetEntries(KEY, "killLog")
  expect(label .. ": Zahl", #all, count)
  local sorted, eigen = true, 0
  for i, entry in ipairs(all) do
    if i > 1 and entry.time < all[i - 1].time then sorted = false end
    if entry.name == "eigen" then eigen = eigen + 1 end
  end
  expect(label .. ": nach Zeit", sorted, true)
  return eigen
end
expect("eigene Kills vollständig", checkKills("nach dem Zusammenführen", 4 * BIG), 2 * BIG)
expect("Eingang umgezogen", #c.killLog, Archive.KEEP_RECENT)
expect("Tooltip-Zählung nach dem Zusammenführen", addon.MobKills.Count("doppelt"), 2 * BIG)
addon.Journal.AddKill("pve", "neu")
checkKills("nach dem nächsten Kill", 4 * BIG + 1)

-- Nur Eingang, kein Archiv-Umzug: Zählung und gelernte XP trotzdem neu
wow.logout()
LevelTimerStatsDB.splitCharacters = { [GUID] = { guid = GUID, name = "Testchar", realm = "",
  currentLevel = { level = 0, counters = {} }, killLog = { kill(999999, "selten") } } }
wow.login({ level = 45, guid = GUID })
expect("vorher unbekannt", addon.MobKills.Count("selten"), 0)
expect("vorher nichts gelernt", addon.MobXp.Learned("selten", nil, 45), nil)
expectTrue("zweites Zusammenführen", addon.SplitEntry.Merge(KEY))
expect("Kills neu gezählt", addon.MobKills.Count("selten"), 1)
expect("XP neu gelernt", addon.MobXp.Learned("selten", nil, 45), 5)

-- Zweitcharakter aus alten Daten ohne Journale: die des Doppel-Eintrags dürfen nicht doppelt ankommen
local ALT, ALT_GUID = "Twink-CAMWOW EU4", "Player-6937-00000002"
LevelTimerStatsDB.characters[ALT] = { guid = ALT_GUID, name = "Twink", realm = "CAMWOW EU4", levelHistory = {},
  currentLevel = { level = 5, seconds = 1, xp = 1, counters = {} } }
LevelTimerStatsDB.splitCharacters = { [ALT_GUID] = { guid = ALT_GUID, name = "Twink", realm = "",
  currentLevel = { level = 0, counters = {} }, killLog = { kill(1, "a"), kill(2, "b") } } }
expectTrue("Zweitcharakter zusammengeführt", addon.SplitEntry.Merge(ALT))
expect("Kills nicht verdoppelt", #Journal.GetEntries(ALT, "killLog"), 2)

expect("keine Lua-Fehler", #wow.errors, 0)
