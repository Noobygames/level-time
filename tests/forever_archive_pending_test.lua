-- Offene Archiv-Löschungen und -Umbenennungen (Archiv beim Anfallen nicht ladbar) laufen in der richtigen Reihenfolge:
-- erst B löschen, dann A in B umbenennen lässt A's Archiv unter B stehen. Alte getrennte Merklisten werden einmal gelesen.
local Archive, Journal = addon.JournalArchive, addon.Journal

local function archiveOf(name)
  local dict = {}
  local codec = addon.RecordCodec.New(Journal.LOGS.killLog.fields)
  local line = codec.Encode({ time = 1, kind = "pve", name = name }, addon.RecordCodec.NewDictionary(dict))
  return { dict = dict, logs = { killLog = { line } } }
end

local function first(key) return (Archive.Entries(key, "killLog")[1] or {}).name end

LevelTimerArchiveDB = { schemaVersion = 1, characters = { ["A-X"] = archiveOf("a"), ["B-X"] = archiveOf("b"),
  ["C-X"] = archiveOf("c"), ["D-X"] = archiveOf("d"), ["E-X"] = archiveOf("e") } }
LevelTimerStatsDB = { characters = { ["A-X"] = { guid = "Player-1-A", name = "A", realm = "X" },
  ["B-X"] = { name = "B", realm = "X" } },
  pendingArchiveDeletes = { ["D-X"] = true, ["E-X"] = true }, pendingArchiveRenames = { ["C-X"] = "D-X" } }
wow.state.addOnsUnavailable = { [Archive.ADDON] = true }
wow.login({ name = "Main", realm = "X", level = 45, guid = "Player-1-M" })
addon.Database.DeleteCharacter("B-X")
wow.logout()
wow.login({ name = "B", realm = "X", level = 45, guid = "Player-1-A" })
wow.state.addOnsUnavailable = nil
wow.logout()
wow.login({ name = "B", realm = "X", level = 45, guid = "Player-1-A" })
expectTrue("Archiv geladen", Archive.Load())
expect("A's Archiv unter B", first("B-X"), "a")
expect("alt: C unter D", first("D-X"), "c")
expect("alt: E gelöscht", first("E-X"), nil)
expect("Merklisten weg",
  LevelTimerStatsDB.pendingArchiveOps or LevelTimerStatsDB.pendingArchiveDeletes or LevelTimerStatsDB.pendingArchiveRenames, nil)
expect("keine Lua-Fehler", #wow.errors, 0)
