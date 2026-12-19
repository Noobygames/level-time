-- LT-797: dichter Live-Tracker: ein Segment je Pflichtboss im Split-Balken, nur nächster Boss, letzter Kill und besiegte
-- Rare als Zeilen; Porträt hat einen Rahmen
local Tracker = addon.InstanceRunTracker

wow.login({ level = 20, xp = 0, xpMax = 100000 })
wow.state.instance = { name = "Die Todesminen", type = "party", difficulty = 1, mapID = 36, maxPlayers = 5 }
wow.fire("PLAYER_ENTERING_WORLD")
Tracker.Refresh()
local layout = Tracker.Layout()
expect("Todesminen: 7 Pflichtbosse (Rare nie im Balken)", layout.bosses, 7)
expect("Todesminen: ein Segment je Pflichtboss", layout.segments, 7)
expect("Reihenabstand", layout.rowSpacing, 4)
expectTrue("Porträtrahmen", layout.portraitBorder)

wow.state.instance = { name = "Geschmolzener Kern", type = "raid", difficulty = 9, mapID = 409, maxPlayers = 40 }
wow.fire("PLAYER_ENTERING_WORLD")
Tracker.Refresh()
layout = Tracker.Layout()
expectTrue("Raid: viele Segmente", layout.segments > 4)

-- LT-569/LT-797: feste Kartenbreite 280 (auch nach Sekunden), nur der nächste Boss als Zeile
local trackerCard = Tracker.Card()
expect("Tracker: feste Breite 280", trackerCard.frame:GetWidth(), 280)
expect("Tracker: nur der nächste Boss", Tracker.Layout().rows, 1)
wow.advance(75)
Tracker.Refresh()
expect("Tracker: Breite bleibt über Sekunden gleich", trackerCard.frame:GetWidth(), 280)
wow.state.instance = { name = "Die Todesminen", type = "party", difficulty = 1, mapID = 36, maxPlayers = 5 }
wow.fire("PLAYER_ENTERING_WORLD")
Tracker.Refresh()
expect("Tracker Todesminen: nur der nächste Boss", Tracker.Layout().rows, 1)

-- Nach zwei Kills: zuletzt besiegter Boss + nächster Boss; Haken und "›" in eigener Spalte, keine Fußzeile
local Bosses = addon.InstanceBosses
local mines = Bosses.List(36, 1)
wow.fire("ENCOUNTER_END", mines[1], "Boss1", 1, 5, 1)
wow.fire("ENCOUNTER_END", mines[2], "Boss2", 1, 5, 1)
Tracker.Refresh()
local lines = Tracker.Lines()
expect("Todesminen nach 2 Kills: 2 Zeilen (zuletzt besiegt, nächster)", Tracker.Layout().rows, 2)
expectTrue("Zuletzt besiegter Boss sichtbar", lines:find(Bosses.Name(mines[2]), 1, true) ~= nil)
expectTrue("Früherer Boss eingeklappt", lines:find(Bosses.Name(mines[1]), 1, true) == nil)
expectTrue("Keine Fußzeile", lines:find("Kills", 1, true) == nil)

-- LT-767 Skip-Runs: Bosse übersprungen, der nächste Kill setzt neu an; Endboss tot = Lauf abgeschlossen
local regular = {}
for _, id in ipairs(mines) do
  if not Bosses.IsRare(id) then regular[#regular + 1] = id end
end
local skipTo = regular[#regular - 1]  -- vorletzter regulärer Boss: alle dazwischen ausgelassen
wow.fire("ENCOUNTER_END", skipTo, "Boss", 1, 5, 1)
Tracker.Refresh()
lines = Tracker.Lines()
expectTrue("Skip: nächster Boss ist der Endboss", lines:find("›|r  " .. Bosses.Name(regular[#regular]), 1, true) ~= nil)
expectTrue("Skip: übersprungene Bosse sind Lücken im Balken", Tracker.Layout().segments == #regular)
expectTrue("Skip: ausgelassener Boss ist nicht der nächste", lines:find(Bosses.Name(regular[3]), 1, true) == nil)
wow.fire("ENCOUNTER_END", regular[#regular], "Endboss", 1, 5, 1)
Tracker.Refresh()
lines = Tracker.Lines()
expectTrue("Endboss tot: kein nächster Boss mehr", lines:find("›", 1, true) == nil)
expectTrue("Endboss tot: Lauf abgeschlossen", addon.InstanceRuns.IsCompleted(addon.History.GetInstanceLog(addon.characterKey)[1]))
