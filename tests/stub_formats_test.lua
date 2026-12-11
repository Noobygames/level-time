-- Stub-Helfer für echte Forever-Datenformate (LT-718): Item-Links und Bosskampf.
expect("Forever-Link", wow.itemLink(17078, "Umhang", 4), "|cnIQ4:|Hitem:17078::::::::70:::::|h[Umhang]|h|r")
expect("Forever-Link Standardqualität", wow.itemLink(5, "X"):sub(1, 7), "|cnIQ2:")
expect("Hex-Link", wow.hexItemLink(19382, "Ring", 4), "|cffa335ee|Hitem:19382::::::::70:::::|h[Ring]|h|r")

wow.login({ level = 20 })
local events = {}
addon.RegisterEvent("ENCOUNTER_START", function(...) events[#events + 1] = { "start", ... } end)
addon.RegisterEvent("ENCOUNTER_END", function(...) events[#events + 1] = { "end", ... } end)
wow.startEncounter(100, "Boss")
expect("Chat-Sperre im Kampf", C_ChatInfo.InChatMessagingLockdown(), true)
wow.endEncounter(100, "Boss", true)
expect("Chat-Sperre danach weg", C_ChatInfo.InChatMessagingLockdown(), false)
expect("beide Events gefeuert", #events, 2)
expect("Start-Argumente", events[1][3], "Boss")
expect("Ende mit Erfolg", events[2][6], 1)
wow.endEncounter(100, "Boss", false)
expect("Ende ohne Erfolg", events[3][6], 0)
