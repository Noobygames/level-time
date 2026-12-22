-- Aufgehobener Doppel-Eintrag "Name-" (leerer Realm, gleiche GUID) eines Charakters: Core/Database.lua legt ihn unter
-- LevelTimerStatsDB.splitCharacters[GUID] ab (LT-414). Hier kann der Spieler ihn in den echten Eintrag
-- zusammenführen (Zähler addieren, Journale nach Zeit einsortieren) oder verwerfen. Nie automatisch.
local _, ns = ...

local SplitEntry = {}
ns.SplitEntry = SplitEntry

local Database = ns.Database

local function stats()
  return LevelTimerStatsDB
end

-- Aufgehobener Eintrag zum Charakter characterKey (gleiche GUID), sonst nil
function SplitEntry.Find(characterKey)
  local character = stats().characters[characterKey]
  local split = character and character.guid and stats().splitCharacters and stats().splitCharacters[character.guid]
  if type(split) ~= "table" then return nil end
  return split
end

-- Schlüssel, unter dem der Eintrag früher lag (und unter dem das Journal-Archiv liegt)
local function splitKey(split)
  return Database.CharacterKey(split.name or "?", "")
end

-- Spielzeit (Sekunden) des aufgehobenen Eintrags: Level-Historie plus aktuelles Level
function SplitEntry.Seconds(split)
  local sum = split.currentLevel and split.currentLevel.seconds or 0
  for _, record in pairs(split.levelHistory or {}) do sum = sum + (record.seconds or 0) end
  return sum
end

-- Alle Zahlen aus src in dst addieren (Tabellen rekursiv; fehlende Felder werden übernommen)
local function addNumbers(dst, src)
  for key, value in pairs(src) do
    if type(value) == "number" and type(dst[key] or 0) == "number" then
      -- Höchstwert-Zähler addiert man nicht, sondern nimmt den größeren
      dst[key] = ns.Stats.MAX_COUNTERS[key] and math.max(dst[key] or 0, value) or (dst[key] or 0) + value
    elseif type(value) == "table" and type(dst[key]) == "table" then
      addNumbers(dst[key], value)
    elseif dst[key] == nil then
      dst[key] = value
    end
  end
end

-- Spielzeit, XP und Zähler eines Levels; Spielzeit und XP sind Gesamtstände des Levels (nicht addieren), Zähler schon
local function addLevel(dst, src)
  dst.seconds = math.max(dst.seconds or 0, src.seconds or 0)
  dst.xp = math.max(dst.xp or 0, src.xp or 0)
  dst.counters = dst.counters or {}
  addNumbers(dst.counters, src.counters or {})
  dst.partial = dst.partial or src.partial
  dst.completedAt = dst.completedAt or src.completedAt
  dst.totalPlayed = dst.totalPlayed or src.totalPlayed
end

-- Level des Doppel-Eintrags (abgeschlossene und laufendes) in das gleiche Level des echten Eintrags addieren
local function addToLevel(target, level, record)
  local destination = target.currentLevel.level == level and target.currentLevel or target.levelHistory[level]
  if destination then
    addLevel(destination, record)
  else  -- Level kennt der echte Eintrag nicht: als abgeschlossenes Level übernehmen
    target.levelHistory[level] = record
  end
end

local function mergeLevels(target, split)
  for level, record in pairs(split.levelHistory or {}) do addToLevel(target, level, record) end
  local current = split.currentLevel
  if current and current.level and current.level > 0 then addToLevel(target, current.level, current) end
end

-- Listen aneinanderhängen und nach field (Zeitpunkt) sortieren
local function mergeList(target, split, key, field)
  if not split[key] then return end
  target[key] = target[key] or {}
  for _, entry in ipairs(split[key]) do table.insert(target[key], entry) end
  table.sort(target[key], function(a, b) return (a[field] or 0) < (b[field] or 0) end)
end

-- Laufende Session des Doppel-Eintrags ist vorbei: sie kommt in die Historie
local function mergeSessions(target, split)
  mergeList(target, split, "sessionHistory", "startedAt")
  local session = split.currentSession
  if session and session.startedAt and session.counters then
    mergeList(target, { sessionHistory = { ns.Session.ToRecord(session) } }, "sessionHistory", "startedAt")
  end
end

-- Schlüsselweise vereinigen; vorhandene Werte des echten Eintrags gewinnen
local UNION_KEYS = {
  "questStarts", "trackerCollapsed", "hiddenDungeonQuestHints", "hiddenDungeonQuests", "questLeftovers", "junkMarks",
  "questSpecialItems", "questStartItems", "dungeonQuestZonesShown", "cvarOriginals", "chatColorOriginals",
  "chatFontOriginals",
}
-- Zustände des laufenden Spiels bzw. eigens behandelte Daten: nicht als ganzer Wert übernehmen
local NOT_COPIED = {
  currentLevel = true, levelHistory = true, currentSession = true, currentRun = true, instanceVisits = true,
  instanceLogout = true, battlegroundStart = true, ssfLeft = true, chatHistory = true, runCheck = true,
  archivedKills = true,
}

-- Je Schlüssel der größere bzw. neuere Wert
local function takeMax(target, split, key)
  if split[key] then target[key] = math.max(target[key] or split[key], split[key]) end
end

local function mergeRecords(target, split)
  for kind, record in pairs(split.critRecord or {}) do
    target.critRecord = target.critRecord or {}
    local old = target.critRecord[kind]
    if not old or (record.amount or 0) > (old.amount or 0) then target.critRecord[kind] = record end
  end
  for faction, entry in pairs(split.reputationGains or {}) do
    target.reputationGains = target.reputationGains or {}
    local old = target.reputationGains[faction] or { amount = 0 }
    old.amount = old.amount + (entry.amount or 0)
    takeMax(old, entry, "last")
    target.reputationGains[faction] = old
  end
  for key, readyAt in pairs(split.professionCooldowns or {}) do
    target.professionCooldowns = target.professionCooldowns or {}
    takeMax(target.professionCooldowns, { [key] = readyAt }, key)
  end
end

-- Alles außerhalb von Leveln und Journalen. Was der echte Eintrag gar nicht hat, wird übernommen.
local function mergeFields(target, split)
  mergeSessions(target, split)
  mergeList(target, split, "battlegrounds", "time")
  mergeList(target, split, "customSplits", "time")
  mergeRecords(target, split)
  for _, key in ipairs({ "zoneStats", "dailyStats", "playHours" }) do
    if split[key] then
      target[key] = target[key] or {}
      addNumbers(target[key], split[key])
    end
  end
  for _, key in ipairs(UNION_KEYS) do
    if split[key] then
      target[key] = target[key] or {}
      for innerKey, value in pairs(split[key]) do
        if target[key][innerKey] == nil then target[key][innerKey] = value end
      end
    end
  end
  if split.ssfLogouts then target.ssfLogouts = (target.ssfLogouts or 0) + split.ssfLogouts end
  for _, key in ipairs({ "lastDeathPlayed", "lastSeen", "played" }) do takeMax(target, split, key) end
  if split.runCategory then target.runCategory = ns.RunCategory.Worse(target.runCategory, split.runCategory) end
  for key, value in pairs(split) do
    -- Journale kommen erst danach über Journal.MergeEntries, sonst lägen sie doppelt im Ziel
    if target[key] == nil and not NOT_COPIED[key] and not ns.Journal.LOGS[key] then target[key] = value end
  end
  target.runCheck = nil  -- Level-Zeiten haben sich geändert: die Prüfkette beginnt beim nächsten Login neu
end

-- Journal-Einträge des aufgehobenen Eintrags: Archiv unter seinem alten Schlüssel (nur, wenn dort nicht inzwischen
-- ein anderer Charakter liegt), Eingang und sein offener Instanz-Lauf
local function entriesOf(split, logName)
  local all = {}
  local key = splitKey(split)
  if stats().characters[key] == nil then
    for _, entry in ipairs(ns.JournalArchive.Entries(key, logName)) do all[#all + 1] = entry end
  end
  for _, entry in ipairs(split[logName] or {}) do all[#all + 1] = entry end
  if logName == "instanceLog" and split.currentRun and split.currentRun.startedAt then
    all[#all + 1] = ns.Journal.InstanceEntry(split.currentRun)
  end
  return all
end

-- Archiv-Daten des Doppel-Eintrags löschen (Zuhörer von Database.DeleteCharacter), nur wenn der Schlüssel frei ist
local function dropArchive(split)
  local key = splitKey(split)
  if stats().characters[key] == nil then Database.DeleteCharacter(key) end
end

local function remove(characterKey)
  stats().splitCharacters[stats().characters[characterKey].guid] = nil
end

-- In den Eintrag characterKey zusammenführen und den aufgehobenen Eintrag entfernen; false, wenn es keinen gibt oder
-- das Journal-Archiv nicht geladen werden kann (sonst gingen die archivierten Journale verloren)
function SplitEntry.Merge(characterKey)
  local split = SplitEntry.Find(characterKey)
  if not split or not ns.JournalArchive.Load() then return false end
  local target = stats().characters[characterKey]
  mergeLevels(target, split)
  mergeFields(target, split)
  for logName in pairs(ns.Journal.LOGS) do
    ns.Journal.MergeEntries(characterKey, logName, ns.JournalArchive.Entries(characterKey, logName),
      entriesOf(split, logName))
  end
  -- Alles liegt jetzt nach Zeit sortiert im Eingang: das alte Archiv verwerfen und neu umziehen
  ns.JournalArchive.Rearchive(characterKey)
  dropArchive(split)
  remove(characterKey)
  ns.Debug("core", "split entry merged into %s", characterKey)
  return true
end

-- Aufgehobenen Eintrag samt Archiv verwerfen
function SplitEntry.Discard(characterKey)
  local split = SplitEntry.Find(characterKey)
  if not split then return false end
  dropArchive(split)
  remove(characterKey)
  ns.Debug("core", "split entry of %s discarded", characterKey)
  return true
end

-- Alle aufgehobenen Einträge: { { characterKey, seconds } } (für die Prüfung)
function SplitEntry.List()
  local list = {}
  for key, character in pairs(stats().characters) do
    local split = SplitEntry.Find(key)
    if split then list[#list + 1] = { characterKey = key, guid = character.guid, seconds = SplitEntry.Seconds(split) } end
  end
  return list
end
