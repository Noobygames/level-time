-- Würfeln in WoW Forever mit der echten Ereignisfolge (Debug-Log 2026-12-21): Wahlen, Historie dazwischen, Würfe,
-- Gewinnerzeile, erst dann der letzte Historien-Stand; Spieler heißen "Vorname Nachname" (LT-811).
local LootRolls = addon.LootRolls

local ITEM = "|cnIQ2:|Hitem:9747::::::::20:1486::1:1:12720:1:28:5256:::::|h[Einfache Kniehosen der Eule]|h|r"
local A, B = 354864897, 354864898
LOOT_ROLL_GREED = "|HlootHistory:%d|h[Beute]|h: %s hat für %s Gier ausgewählt"
LOOT_ROLL_GREED_SELF = "|HlootHistory:%d|h[Beute]|h: Ihr habt \"Gier\" ausgewählt für: %s"
LOOT_ROLL_ROLLED_GREED = "|HlootHistory:%d|h[Beute]|h: Wurf für Gold: %d für %s von %s"
LOOT_ROLL_WON = "|HlootHistory:%d|h[Beute]|h: Gewonnen von %s: %s"

local I, S, M = "Inarius Luminis", "Lazren Nerzal", "Mobius Welinur"
wow.login({ name = "Lazren", surname = "Nerzal", inGroup = true, groupSize = 3, units = {
  party1 = { name = "Inarius", surname = "Luminis", class = "PALADIN", isPlayer = true },
  party2 = { name = "Mobius", surname = "Welinur", class = "MAGE", isPlayer = true } } })
addon.db.lootRollHistory = true
addon.ApplySettings()
expect("Namen der Gruppe mit Nachnamen", table.concat(LootRolls.GroupNames(), ","), S .. "," .. I .. "," .. M)

local function drop(id, infos, winner)
  local list = {}
  for i, info in ipairs(infos) do
    list[i] = { playerName = info[1], playerClass = "MAGE", state = info[2], roll = info[3] }
  end
  wow.state.lootDrops = wow.state.lootDrops or {}
  wow.state.lootDrops["0:" .. id] = { itemHyperlink = ITEM, rollInfos = list, winner = winner, allPassed = false }
  wow.fire("LOOT_HISTORY_UPDATE_DROP", 0, id)
end
local function chat(id, text) wow.fire("CHAT_MSG_LOOT", "|HlootHistory:" .. id .. "|h[Beute]|h: " .. text) end

wow.state.lootRolls = { [1] = { link = ITEM }, [2] = { link = ITEM } }
wow.fire("START_LOOT_ROLL", 1, 60000, A)
wow.fire("START_LOOT_ROLL", 2, 60000, B)
local second = LootRolls.Get(2)

chat(A, I .. " hat für " .. ITEM .. " Gier ausgewählt")
drop(A, { { I, 3 }, { S, 4 }, { M, 4 } })
chat(A, "Ihr habt \"Gier\" ausgewählt für: " .. ITEM)
drop(A, { { I, 3 }, { S, 3 }, { M, 4 } })
chat(A, M .. " hat für " .. ITEM .. " Gier ausgewählt")
chat(A, "Wurf für Gold: 95 für " .. ITEM .. " von " .. I)
chat(A, "Wurf für Gold: 83 für " .. ITEM .. " von " .. M)
chat(A, "Wurf für Gold: 6 für " .. ITEM .. " von " .. S)
chat(A, "Gewonnen von " .. I .. ": " .. ITEM)

local function entries() return addon.Journal.GetEntries(addon.characterKey, "rollLog") end
expect("ein Eintrag", #entries(), 1)
local entry = entries()[1]
expect("alle Wahlen", entry.greed, 3)
expect("Gewinner", entry.winner, I)
expect("Gewinner-Wurf", entry.winnerRoll, 95)
expect("eigene Wahl", entry.ownChoice, "greed")
expect("eigener Wurf", entry.ownRoll, 6)

-- Der letzte Historien-Stand des fertigen Wurfs darf den zweiten gleichen Gegenstand nicht übernehmen
drop(A, { { I, 3, 95 }, { M, 3, 83 }, { S, 3, 6 } }, { playerName = I, roll = 95 })
expect("zweiter Wurf noch offen", LootRolls.Get(2), second)
expect("zweiter Wurf ohne Gewinner", second.winner, nil)
expect("weiter ein Eintrag", #entries(), 1)

drop(B, { { M, 3, 50 }, { S, 5 }, { I, 5 } }, { playerName = M, roll = 50 })
expect("zweiter Wurf fertig", LootRolls.Get(2), nil)
expect("zweiter Gewinner", entries()[2].winner, M)
expect("eigenes Passen", entries()[2].ownChoice, "pass")

-- Ohne Verknüpfung beim Start (Wurf beim Einschalten übernommen): der fertige Fund bleibt trotzdem fertig
wow.state.lootRolls = { [3] = { link = ITEM }, [4] = { link = ITEM } }
wow.fire("START_LOOT_ROLL", 3, 60000)
wow.fire("START_LOOT_ROLL", 4, 60000)
drop(11, { { I, 3, 70 } }, { playerName = I, roll = 70 })
drop(11, { { I, 3, 70 } }, { playerName = I, roll = 70 })
expect("Wiederholung trifft den zweiten nicht", LootRolls.Get(4) ~= nil, true)
expect("keine Lua-Fehler", #wow.errors, 0)
