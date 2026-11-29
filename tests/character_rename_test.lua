-- Umbenannter Charakter (LT-487): gleiche GUID unter neuem Namen -> der Eintrag zieht unter den neuen Schlüssel um
-- (kein zweiter Charakter), sein Archiv und sein gewähltes Profil ziehen mit.
local GUID = "Player-1-AAAA"
local OLD, NEW = "Altname-Testrealm", "Neuname-Testrealm"

wow.login({ level = 30, name = "Altname", guid = GUID })
expect("alter Schlüssel", addon.characterKey, OLD)
addon.character.marker = 42
addon.Profiles.SaveAs("Mein Profil")
expect("Profil gewählt", LevelTimerDB.characterProfiles[OLD], "Mein Profil")
expectTrue("Archiv geladen", addon.JournalArchive.Load())
LevelTimerArchiveDB.characters[OLD] = { dict = {}, logs = { kills = { "x" } } }
wow.logout()

wow.login({ level = 30, name = "Neuname", guid = GUID })
expect("neuer Schlüssel", addon.characterKey, NEW)
expect("Daten umgezogen", addon.character.marker, 42)
expect("alter Eintrag weg", LevelTimerStatsDB.characters[OLD], nil)
expect("Name aktualisiert", addon.character.name, "Neuname")
expect("alter Schlüssel abfragbar", addon.Database.RenamedFrom(), OLD)
expect("Archiv umgezogen", LevelTimerArchiveDB.characters[NEW].logs.kills[1], "x")
expect("altes Archiv weg", LevelTimerArchiveDB.characters[OLD], nil)
expect("Profil umgezogen", LevelTimerDB.characterProfiles[NEW], "Mein Profil")
expect("Profil aktiv", LevelTimerDB.activeProfile, "Mein Profil")

-- Nächster Login unter dem neuen Namen: nichts zieht mehr um
wow.logout()
wow.login({ level = 30, name = "Neuname", guid = GUID })
expect("kein Umzug mehr", addon.Database.RenamedFrom(), nil)
expect("Daten bleiben", addon.character.marker, 42)

-- Anderer Charakter (andere GUID) mit neuem Namen: eigener Eintrag, nichts zieht um
wow.logout()
wow.login({ level = 5, name = "Dritter", guid = "Player-1-CCCC" })
expect("anderer Charakter: eigener Eintrag", addon.character.marker, nil)
expect("Neuname bleibt", LevelTimerStatsDB.characters[NEW].marker, 42)
expect("keine Lua-Fehler", #wow.errors, 0)
