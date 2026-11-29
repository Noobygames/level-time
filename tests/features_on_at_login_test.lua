-- LT-525: schon eingeschaltete Funktionen melden Präfix und Chatfilter beim Login an (nicht erst beim Umschalten)
LevelTimerDB = { friendRace = true, partyQuestSync = true, filterDrunkSpam = true }
wow.login({ name = "Testchar", realm = "Testrealm", level = 10 })
expect("Freundesrennen an: Präfix beim Login", wow.addonPrefixes[addon.FriendRace.PREFIX], true)
expect("Questabgleich an: Präfix beim Login", wow.addonPrefixes[addon.PartyQuestSync.PREFIX], true)
expect("Betrunken-Filter an: Filter beim Login am Chat", #(wow.chatFilters["CHAT_MSG_SYSTEM"] or {}), 1)
addon.Set("filterDrunkSpam", false)
expect("Betrunken-Filter aus: Filter wieder weg", #wow.chatFilters["CHAT_MSG_SYSTEM"], 0)
expect("keine Lua-Fehler", #wow.errors, 0)
