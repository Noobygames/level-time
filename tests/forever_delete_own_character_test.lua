-- LT-814: eigene Statistik löschen, wenn der Client keinen Realm nennt (WoW Forever): kein zweiter Eintrag "Name-",
-- Profil und gemerkte CVar-Originale bleiben, auch nach dem Neuanmelden.
local GUID = "Player-6937-00064C3C"
local KEY = "Testchar-CAMWOW EU4 Realm 3 PvE"
LevelTimerStatsDB = { characters = {
  [KEY] = { guid = GUID, name = "Testchar", surname = "Sturmwind", realm = "CAMWOW EU4 Realm 3 PvE" },
} }
wow.state.realm, wow.state.surname = "", "Sturmwind"
wow.login({ level = 45, guid = GUID })
addon.Profiles.SaveAs("Mein")
addon.character.cvarOriginals = { cameraDistanceMaxZoomFactor = "1.9" }

local function check(label)
  expect(label .. ": derselbe Schlüssel", addon.characterKey, KEY)
  expect(label .. ": kein Name- Eintrag", LevelTimerStatsDB.characters["Testchar-"], nil)
  expect(label .. ": Name", addon.character.name, "Testchar")
  expect(label .. ": Nachname", addon.character.surname, "Sturmwind")
  expect(label .. ": CVar-Original", (addon.character.cvarOriginals or {}).cameraDistanceMaxZoomFactor, "1.9")
  expect(label .. ": Profil", addon.Profiles.GetActive(), "Mein")
end
addon.DeleteCharacter(KEY)
check("nach dem Löschen")
wow.logout()
wow.login({ level = 45, guid = GUID })
check("nach dem Relog")
expect("keine Fehler", #wow.errors, 0)
