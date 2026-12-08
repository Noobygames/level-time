-- Wechsel von Battle Time allein auf Level Time: Partien aus BattleTimeDB ziehen beim Login in den Verlauf von
-- Level Time um (nach Zeit sortiert, Doppel übersprungen) und verschwinden aus BattleTimeDB.
local GUID = "Player-6937-00ABCDEF"
local WSG = { time = 1000, map = "Warsong Gulch", result = "win" }
BattleTimeDB = { settings = {}, characters = {
  ["Testchar-" .. GUID] = { guid = GUID, battlegrounds = { WSG, { time = 3000, map = "Arathi Basin", result = "loss" } } },
} }
wow.login({ level = 30, guid = GUID })
local list = addon.character.battlegrounds
expect("Partien übernommen", #list, 2)
expect("älteste zuerst", list[1].map, "Warsong Gulch")
expect("aus BattleTimeDB entfernt", #BattleTimeDB.characters["Testchar-" .. GUID].battlegrounds, 0)
expect("Verlauf zeigt sie", #battleTime.BattlegroundHistory.GetAll(addon.characterKey), 2)

-- Login erneut (OnLogin läuft wieder): nichts doppelt
BattleTimeDB.characters["Testchar-" .. GUID].battlegrounds = { WSG, { time = 2000, map = "Alterac Valley" } }
wow.logout()
wow.login({ level = 30, guid = GUID })
list = addon.character.battlegrounds
expect("Doppel übersprungen, neue einsortiert", #list, 3)
expect("nach Zeit sortiert", list[2].map, "Alterac Valley")

-- Zwei Einträge mit derselben GUID (allein unter "Name-GUID" und "Name-Realm" angelegt): beide ziehen um
BattleTimeDB.characters["Testchar-" .. GUID].battlegrounds = { { time = 4000, map = "Warsong Gulch" } }
BattleTimeDB.characters[addon.characterKey] = { guid = GUID, battlegrounds = { { time = 5000, map = "Arathi Basin" } } }
wow.logout()
wow.login({ level = 30, guid = GUID })
expect("beide Einträge übernommen", #addon.character.battlegrounds, 5)
expect("zweiter Eintrag geleert", #BattleTimeDB.characters[addon.characterKey].battlegrounds, 0)

-- Kaputte gespeicherte Daten: kein Fehler beim Login
BattleTimeDB.characters["Kaputt"] = { guid = GUID, battlegrounds = { "x", false } }
BattleTimeDB.characters["Kaputt2"] = { guid = GUID, battlegrounds = true }
wow.logout()
wow.login({ level = 30, guid = GUID })
expect("keine Lua-Fehler", #wow.errors, 0)
