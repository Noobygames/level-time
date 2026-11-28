-- Quest-Splits (LT-455): abgebrochene Quests zählen nicht ab dem alten Start.
-- Login ohne /played-Antwort: ein gespeicherter alter Start gilt nach erneuter Annahme nicht weiter
wow.login({ name = "Neu", level = 5, playedSeconds = false })
addon.character.questStarts[52] = 500
wow.fire("QUEST_ACCEPTED", 52)
expect("ohne Spielzeit kein alter Start", addon.character.questStarts[52], nil)

wow.fire("TIME_PLAYED_MSG", 1000, 0)
wow.fire("QUEST_ACCEPTED", 50)
expectTrue("Start gemerkt", addon.character.questStarts[50] ~= nil)
wow.fire("QUEST_REMOVED", 50)
expect("abgebrochen: Start vergessen", addon.character.questStarts[50], nil)

-- QUEST_REMOVED vor QUEST_TURNED_IN (Reihenfolge je Client): die Dauer bleibt
wow.fire("QUEST_ACCEPTED", 51)
wow.advance(100)
wow.fire("QUEST_REMOVED", 51)
wow.fire("QUEST_TURNED_IN", 51, 10, 0)
expect("Abgabe nach QUEST_REMOVED", addon.character.questLog[#addon.character.questLog].duration, 100)
