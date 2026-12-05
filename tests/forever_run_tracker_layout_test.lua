-- LT-401/LT-583: Live-Tracker zeigt bis 4 Bosse ausgeklappt, mehr eingeklappt (zuletzt besiegt, nächster, besiegte Rare);
-- Porträt hat einen Rahmen
local Tracker = addon.InstanceRunTracker

wow.login({ level = 20, xp = 0, xpMax = 100000 })
wow.state.instance = { name = "Die Todesminen", type = "party", difficulty = 1, mapID = 36, maxPlayers = 5 }
wow.fire("PLAYER_ENTERING_WORLD")
Tracker.Refresh()
local layout = Tracker.Layout()
expect("Todesminen: 7 Einträge (ungetöteter Rare Miner Johnson fehlt)", layout.bosses, 7)
expect("Todesminen (7 Einträge): eingeklappt", layout.expanded, false)
expect("Reihenabstand", layout.rowSpacing, 4)
expectTrue("Porträtrahmen", layout.portraitBorder)

wow.state.instance = { name = "Geschmolzener Kern", type = "raid", difficulty = 9, mapID = 409, maxPlayers = 40 }
wow.fire("PLAYER_ENTERING_WORLD")
Tracker.Refresh()
layout = Tracker.Layout()
expectTrue("viele Bosse: mehr als die Schwelle", layout.bosses > layout.collapseAbove)
expect("viele Bosse: eingeklappt", layout.expanded, false)

-- LT-569: feste Kartenbreite (auch nach Sekunden), eine Zeile je sichtbarem Boss (nächster + "+N weitere")
local trackerCard = Tracker.Card()
expect("Tracker: feste Breite 340", trackerCard.frame:GetWidth(), 340)
expect("Tracker eingeklappt: nächster Boss + Rest", Tracker.Layout().rows, 2)
wow.advance(75)
Tracker.Refresh()
expect("Tracker: Breite bleibt über Sekunden gleich", trackerCard.frame:GetWidth(), 340)
wow.state.instance = { name = "Die Todesminen", type = "party", difficulty = 1, mapID = 36, maxPlayers = 5 }
wow.fire("PLAYER_ENTERING_WORLD")
Tracker.Refresh()
expect("Tracker Todesminen: nächster Boss + Rest", Tracker.Layout().rows, 2)

-- Nach zwei Kills: zuletzt besiegter + nächster Boss + "+N weitere"; Haken und "›" in eigener Spalte, keine Fußzeile
local Bosses = addon.InstanceBosses
local mines = Bosses.List(36, 1)
wow.fire("ENCOUNTER_END", mines[1], "Boss1", 1, 5, 1)
wow.fire("ENCOUNTER_END", mines[2], "Boss2", 1, 5, 1)
Tracker.Refresh()
local lines = Tracker.Lines()
expect("Todesminen nach 2 Kills: 3 Zeilen (zuletzt besiegt, nächster, Rest)", Tracker.Layout().rows, 3)
expectTrue("Zuletzt besiegter Boss sichtbar", lines:find(Bosses.Name(mines[2]), 1, true) ~= nil)
expectTrue("Früherer Boss eingeklappt", lines:find(Bosses.Name(mines[1]), 1, true) == nil)
expectTrue("Keine Fußzeile", lines:find("Kills", 1, true) == nil)
