-- LT-490: Level-Up kurz nach /reload, bevor der Server /played beantwortet hat: die Level-Zeit ist der beim Logout
-- gesicherte Stand plus die Zeit seit dem Login.
wow.login({ level = 10, xp = 0, xpMax = 1000, playedSeconds = 500 })
wow.advance(100)
wow.logout()

wow.login({ level = 10, xp = 0, xpMax = 1000, playedSeconds = false })
expect("Gesamtzeit noch unbekannt", addon.PlayedTime.GetTotalSeconds(), nil)
wow.advance(2)
wow.levelUp(11, 1200)
expectNear("Level-Zeit gespeichert", addon.character.levelHistory[10].seconds, 602, 0.5)

-- Level änderte sich ohne laufendes Addon: Zähler des verlassenen Levels bleiben als teilweise erfasste Zeile erhalten
wow.logout()
wow.login({ level = 11, xp = 0, xpMax = 1000, playedSeconds = 700 })
local Stats = addon.Stats
Stats.Increment(Stats.PVE_KILLS, 4)
wow.logout()
wow.login({ level = 12, xp = 0, xpMax = 1000, playedSeconds = 800 })
local row = addon.character.levelHistory[11]
expect("verlassenes Level gesichert", row.counters.pveKills, 4)
expectTrue("teilweise erfasst", row.partial)
expect("Spielzeit unbekannt", row.seconds, nil)
expect("neues Level frisch", addon.character.currentLevel.counters.pveKills, 0)
expect("keine Lua-Fehler (Level)", #wow.errors, 0)
