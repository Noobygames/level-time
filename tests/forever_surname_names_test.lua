-- WoW Forever: Mitspieler-Gedächtnis und Zauber-Link-Filter vergleichen "Vorname Nachname" (LT-811).
wow.login({ name = "Lazren", surname = "Nerzal", inGroup = true, groupSize = 2, units = {
  party1 = { name = "Inarius", surname = "Luminis", class = "PALADIN", isPlayer = true } } })
local Players = addon.LFGPlayers

-- Alter Eintrag nur mit Vornamen: bleibt lesbar, gehört aber keinem Fremden mit gleichem Vornamen
addon.db.lfgPlayers = { inarius = { name = "Inarius", time = 1, rating = Players.DOWN } }
wow.fire("GROUP_ROSTER_UPDATE")
expect("ganzer Name gemerkt", Players.Get("Inarius Luminis").name, "Inarius Luminis")
expect("alter Eintrag lesbar", Players.Get("Inarius").rating, Players.DOWN)
expect("alte Bewertung nicht am Fremden", Players.Marker("Inarius Luminis"), "")
Players.ToggleRating("Inarius Luminis", Players.UP)
expectTrue("Marker an der Gruppenanzeige", Players.Marker("Inarius Luminis"):find("+", 1, true) ~= nil)
expect("anderer Nachname ohne Marker", Players.Marker("Inarius Andere"), "")

-- Abstimmung nennt womöglich nur den Vornamen: kein Abbruch
wow.state.instance = { name = "Die Todesminen", type = "party" }
function GetLFGBootProposal() return true, false, false, "Inarius" end
wow.fire("LFG_BOOT_PROPOSAL_UPDATE")
wow.state.units.party1 = { name = "Brakk", surname = "Us" }
wow.fire("GROUP_ROSTER_UPDATE")
expect("abgewählt ist kein Abbrecher", Players.Get("Inarius Luminis").leaves, nil)

local spellLink = "Tank |cff71d5ff|Hspell:2139:0|h[Gegenzauber]|h|r"
addon.Set("filterSpellLinks", true)
wow.state.inCombat = true
expect("eigene Zeile bleibt", wow.chatFiltered("CHAT_MSG_PARTY", spellLink, "Lazren Nerzal"), false)
expect("fremde Zeile weg", wow.chatFiltered("CHAT_MSG_PARTY", spellLink, "Lazren Andere"), true)
expect("keine Lua-Fehler", #wow.errors, 0)

-- Freundes-Rennen: Flüsterziel behält den Trenner zwischen Vor- und Nachname
addon.Set("friendRace", true)
wow.state.units.target = { name = "Anna", surname = "Schmidt", isPlayer = true }
wow.addonMessages = {}
NotifyInspect("target")
for _ = 1, 3 do wow.advance(1); wow.update(1) end
local whisper
for _, m in ipairs(wow.addonMessages) do if m.chatType == "WHISPER" then whisper = m end end
expect("Flüsterziel", whisper and whisper.target, "Anna Schmidt")
