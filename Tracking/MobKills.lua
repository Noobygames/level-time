-- Wie oft der Charakter Gegner eines Namens getötet hat (Roadmap 499, Tooltip-Zeile "12-mal getötet").
-- Quelle: PvE-Einträge des Kill-Journals (nur Kills mit XP landen dort). Die Zählung je Name wird einmal aufgebaut und
-- danach mit jedem neuen Kill (Journal.OnAdd) ergänzt, weil Tooltips sehr oft fragen; ändert sich das Archiv (Umzug,
-- Laden), wird neu gezählt.
-- Archivierte Kills (LT-447): ns.character.archivedKills[Name] = Zahl, beim Umzug ins Archiv mitgeschrieben
-- (JournalArchive.lua ruft MobKills.NoteArchived). Der Tooltip liest damit nur diese kleine Tabelle und den Eingang,
-- statt in jeder Sitzung das Load-on-Demand-Archiv zu laden und zu entpacken. Fehlt die Tabelle (Daten von vorher),
-- wird sie einmal je Charakter aus dem Archiv gezählt. Sie zählt weiter, wenn das Archiv seine ältesten Zeilen kappt.
local _, ns = ...

local MobKills = {}
ns.MobKills = MobKills

local counts         -- [Name] = Kills, nil = noch nicht aufgebaut
local countsVersion  -- Archiv-Stand, zu dem counts passt

local function add(target, entry)
  if entry.kind ~= ns.Journal.PVE or type(entry.name) ~= "string" then return end
  target[entry.name] = (target[entry.name] or 0) + 1
end

-- Ein Kill-Eintrag von character zieht ins Archiv um. Ohne Tabelle nichts: ensureArchived zählt dann das ganze Archiv.
function MobKills.NoteArchived(character, entry)
  if type(character.archivedKills) == "table" then add(character.archivedKills, entry) end
end

-- Einmal je Charakter aus dem Archiv zählen; gemerkt nur, wenn es sich laden ließ (sonst nächste Sitzung erneut)
local function ensureArchived()
  if type(ns.character.archivedKills) == "table" then return ns.character.archivedKills end
  local archived = {}
  for _, entry in ipairs(ns.JournalArchive.Entries(ns.characterKey, "killLog")) do add(archived, entry) end
  if ns.JournalArchive.IsLoaded() then ns.character.archivedKills = archived end
  return archived
end

local function ensureCounts()
  local version = ns.JournalArchive.Version()
  if counts and countsVersion == version then return end
  counts = {}
  for name, kills in pairs(ensureArchived()) do counts[name] = kills end
  for _, entry in ipairs(ns.character.killLog or {}) do add(counts, entry) end
  countsVersion = ns.JournalArchive.Version()  -- das einmalige Zählen kann das Archiv erst laden
end

-- Kills dieses Charakters an Gegnern mit diesem Namen (0 ohne Kill)
function MobKills.Count(name)
  if type(name) ~= "string" or not ns.characterKey then return 0 end
  ensureCounts()
  return counts[name] or 0
end

ns.Journal.OnAdd(function(logName, entry)
  if logName == "killLog" and counts then add(counts, entry) end
end)

ns.OnLogin(function() counts = nil end)
