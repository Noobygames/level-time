-- Umbenennung ohne ladbares Archiv und mit vollem Eingang (>KEEP_RECENT): die Umbenennung bleibt vorgemerkt und wird beim
-- späteren Laden VOR dem Umziehen ausgeführt (sonst legt das Umziehen ein neues Archiv unter dem neuen Schlüssel an und
-- das alte bliebe verwaist); die alten Zeilen stehen vor den neuen.
local Archive = addon.JournalArchive
local G, OLD, NEW = "Player-1-DDDD", "Alt2-Testrealm", "Neu2-Testrealm"

local dict = {}
local codec = addon.RecordCodec.New(addon.Journal.LOGS.killLog.fields)
LevelTimerArchiveDB = { schemaVersion = 1, characters = { [OLD] = { dict = dict, logs = { killLog = {
  codec.Encode({ time = 1, kind = "pve", name = "Alt", level = 12, zone = "Wald" }, addon.RecordCodec.NewDictionary(dict)) } } } } }

wow.state.addOnsUnavailable = { [Archive.ADDON] = true }
wow.login({ level = 30, name = "Alt2", guid = G })
for i = 1, Archive.KEEP_RECENT + 10 do
  local list = addon.character.killLog
  list[#list + 1] = { time = 100 + i, kind = "pve", name = "Neu", level = 12, zone = "Wald" }
end
wow.logout()
wow.login({ level = 30, name = "Neu2", guid = G })
expect("Umbenennung vorgemerkt", LevelTimerStatsDB.pendingArchiveRenames[OLD], NEW)

wow.state.addOnsUnavailable = nil
wow.logout()
wow.login({ level = 30, name = "Neu2", guid = G })
expect("Eingang noch voll", #addon.character.killLog, Archive.KEEP_RECENT + 10)
expectTrue("Archiv ladbar", Archive.Load())
expect("nichts mehr vorgemerkt", LevelTimerStatsDB.pendingArchiveRenames, nil)
expect("altes Archiv weg", LevelTimerArchiveDB.characters[OLD], nil)
expect("alte Zeile plus umgezogene", #LevelTimerArchiveDB.characters[NEW].logs.killLog, 11)
expect("Eingang behält die neuesten", #addon.character.killLog, Archive.KEEP_RECENT)
expect("ältester Eintrag zuerst", Archive.Entries(NEW, "killLog")[1].name, "Alt")
expect("neuer Eintrag danach", Archive.Entries(NEW, "killLog")[2].name, "Neu")
expect("keine Lua-Fehler", #wow.errors, 0)
