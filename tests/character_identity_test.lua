-- Charakter-Erkennung über die GUID: Level-Squish setzt nichts zurück, neu erstellter Charakter schon;
-- CVar-Originale bleiben in jedem Fall erhalten. Defekter Eintrag bricht den Login nicht ab.
local KEY = "Testchar-Testrealm"

-- Anderer Charakter mit defektem Eintrag: die Migration darf seine Daten nicht halb verändern (LT-433)
local OTHER = "Zweitchar-Testrealm"
local broken = { schemaVersion = 1, counters = "kaputt", cvarOriginals = { a = "1" } }
LevelTimerStatsDB = { characters = {
  [KEY] = broken,
  [OTHER] = { schemaVersion = 1, counters = "kaputt", marker = 7 },
} }
wow.login({ level = 60, guid = "Player-1-AAAA" })
expect("defekt: alte Daten liegen unter brokenCharacters", LevelTimerStatsDB.brokenCharacters[KEY], broken)
expect("defekt: alte Daten unverändert", broken.schemaVersion, 1)
local other = LevelTimerStatsDB.characters[OTHER]
expect("anderer defekter Charakter: Version bleibt", other.schemaVersion, 1)
expect("anderer defekter Charakter: Daten bleiben", other.marker, 7)
local otherFields = 0
for _ in pairs(other) do otherFields = otherFields + 1 end
expect("anderer defekter Charakter: von der Migration nicht angefasst", otherFields, 3)
LevelTimerStatsDB.characters[OTHER] = nil
expectTrue("Login trotz defektem Eintrag", addon.db ~= nil)
expect("Charakter neu migriert", addon.character.schemaVersion, addon.Database.CHARACTER_SCHEMA_VERSION)
expect("defekt: CVar-Original bleibt", addon.character.cvarOriginals.a, "1")
expectTrue("Fehler gemeldet", #wow.errors > 0)
wow.errors = {}
expect("GUID gespeichert", addon.character.guid, "Player-1-AAAA")

addon.character.marker = true
wow.logout()
wow.login({ level = 10 })
expect("Level-Squish: Daten bleiben", LevelTimerStatsDB.characters[KEY].marker, true)

wow.logout()
LevelTimerStatsDB.characters[KEY].cvarOriginals = { a = "1" }
wow.login({ level = 10, guid = "Player-1-BBBB" })
local character = LevelTimerStatsDB.characters[KEY]
expect("andere GUID: Daten neu", character.marker, nil)
expect("andere GUID: CVar-Original bleibt", character.cvarOriginals.a, "1")
expect("neue GUID gespeichert", character.guid, "Player-1-BBBB")

addon.DeleteCharacter(KEY)
expect("Löschen: aufgehobene defekte Daten sind weg", LevelTimerStatsDB.brokenCharacters[KEY], nil)
expect("Löschen: CVar-Original bleibt", addon.character.cvarOriginals.a, "1")
