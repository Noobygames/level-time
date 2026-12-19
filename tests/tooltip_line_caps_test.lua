-- LT-774: Level-Time-Zeilen an Blizzard-Tooltips sind begrenzt (Taschen-Angebote: Rest als "… und N weitere"), lange Zeilen brechen um.
wow.login({ level = 10 })
addon.db.bagHints = true
addon.BagQuests.IsAvailable = function() return true end
addon.BagQuests.Line = function(offer) return "Angebot " .. offer end
addon.BagQuests.UnitOffers = function() local t = {} for i = 1, 20 do t[i] = i end return t end
addon.BagQuests.UnitMobBag = function() return nil end

local wrapFlags, lines = {}, {}
local tooltip = { AddLine = function(_, text, _, _, _, wrap) table.insert(lines, text); table.insert(wrapFlags, wrap) end }
addon.BagQuestMarks.AddUnitLines(tooltip, "target")
expect("Angebote begrenzt: 6 Zeilen plus Rest", #lines, 7)
expect("Restzeile nennt die Anzahl", lines[7], string.format(addon.L.DUNGEON_QUESTS_MORE, 14))
expectTrue("Angebotszeile bricht um", wrapFlags[1] == true)
