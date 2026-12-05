-- Daten löschen: anderer Charakter verschwindet, eigener beginnt neu.
local Stats = addon.Stats
wow.state.addOnsUnavailable = { LevelTimer_Archive = true }  -- Archiv-Addon aus (LT-503, unten)

wow.login({ level = 57 })
wow.fire("CHAT_MSG_COMBAT_XP_GAIN", "Wolf stirbt, Ihr bekommt 100 Erfahrung.")
local ownKey = addon.characterKey
wow.logout()
wow.login({ name = "Zweitchar", level = 10 })
wow.fire("CHAT_MSG_COMBAT_XP_GAIN", "Wolf stirbt, Ihr bekommt 100 Erfahrung.")
expectTrue("Zweitchar gespeichert", LevelTimerStatsDB.characters["Zweitchar-Testrealm"] ~= nil)

SlashCmdList.LEVELTIMER("history")
expectTrue("Reiter Timeline", wow.click("Verlauf"))
expectTrue("Menü", wow.click("..."))
expectTrue("Löschen im Menü", wow.click("Daten löschen"))
expect("Rückfrage für eingeloggten Charakter", wow.popup.data, "Zweitchar-Testrealm")
StaticPopupDialogs[wow.popup.name].OnAccept(nil, wow.popup.data)
expect("eigene Kills zurückgesetzt", Stats.Get(Stats.LEVEL, Stats.PVE_KILLS), 0)
expect("eigene Session neu", Stats.Get(Stats.SESSION, Stats.PVE_KILLS), 0)
expect("Kill-Liste leer", #addon.character.killLog, 0)
wow.fire("CHAT_MSG_COMBAT_XP_GAIN", "Wolf stirbt, Ihr bekommt 100 Erfahrung.")
expect("zählt nach dem Löschen weiter", Stats.Get(Stats.LEVEL, Stats.PVE_KILLS), 1)

addon.DeleteCharacter(ownKey)
expect("anderer Charakter gelöscht", LevelTimerStatsDB.characters[ownKey], nil)
expect("eingeloggter Charakter bleibt", LevelTimerStatsDB.characters["Zweitchar-Testrealm"] ~= nil, true)

-- LT-503: Doppel-Eintrag, Rekorde, Favorit, Vorlage und Archiv des gelöschten Charakters gehen mit
local key = "Zweitchar-Testrealm"
local guid = addon.character.guid
expectTrue("GUID bekannt", guid ~= nil)
LevelTimerStatsDB.splitCharacters = { [guid] = { name = "Zweitchar" } }
local before = { value = 5, characterKey = "Anderer-Testrealm", at = 1 }
LevelTimerStatsDB.personalRecords = {
  mine = { value = 9, characterKey = key, at = 2, previous = before },
  onlyMine = { value = 3, characterKey = key, at = 2 },
  other = { value = 7, characterKey = "Anderer-Testrealm", at = 3 },
}
LevelTimerStatsDB.runFavorites[key] = true
LevelTimerStatsDB.splitTemplate = { source = key, names = { "Start" }, times = { 10 } }
LevelTimerArchiveDB = { characters = { [key] = { logs = {} }, ["Anderer-Testrealm"] = { logs = {} } } }
addon.DeleteCharacter(key)
expect("Doppel-Eintrag weg", LevelTimerStatsDB.splitCharacters[guid], nil)
expect("abgelöster Rekord gilt wieder", LevelTimerStatsDB.personalRecords.mine, before)
expect("eigener Rekord weg", LevelTimerStatsDB.personalRecords.onlyMine, nil)
expect("fremder Rekord bleibt", LevelTimerStatsDB.personalRecords.other.value, 7)
expect("Favorit weg", LevelTimerStatsDB.runFavorites[key], nil)
expect("Vorlage gehört niemandem mehr", LevelTimerStatsDB.splitTemplate.source, nil)
expect("Vorlage bleibt", LevelTimerStatsDB.splitTemplate.names[1], "Start")
expectTrue("Archiv-Löschung gemerkt", LevelTimerStatsDB.pendingArchiveDeletes[key])
wow.state.addOnsUnavailable = nil
wow.logout()
wow.login({ name = "Zweitchar", level = 10 })
expectTrue("Archiv geladen", addon.JournalArchive.Load())
expect("Archiv nachträglich gelöscht", LevelTimerArchiveDB.characters[key], nil)
expectTrue("fremdes Archiv bleibt", LevelTimerArchiveDB.characters["Anderer-Testrealm"] ~= nil)
expect("Merkliste leer", LevelTimerStatsDB.pendingArchiveDeletes, nil)
