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
