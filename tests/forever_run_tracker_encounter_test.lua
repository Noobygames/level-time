-- Live-Tracker im Raid (WoW Forever, Onyxias Hort): ENCOUNTER_START/END zeigen Boss im Kampf, Versuchszeit und Wipes;
-- die Symbolknöpfe öffnen Guide, Lauf-Fenster und Recap.
local Tracker = addon.InstanceRunTracker
local L = addon.L

wow.login({ level = 60, xp = 0, xpMax = 100000 })
wow.state.instance = { name = "Onyxias Hort", type = "raid", difficulty = 9, mapID = 249, maxPlayers = 40 }
wow.fire("PLAYER_ENTERING_WORLD")
wow.advance(5)
wow.fire("PLAYER_STARTED_MOVING")
wow.advance(30)
Tracker.Refresh()
local lines = Tracker.Lines()
expectTrue("Onyxia als nächster Boss", lines:find("Onyxia", 1, true) ~= nil)
expect("vor dem Pull kein Kampf-Zeichen", lines:find("!", 1, true), nil)

wow.fire("ENCOUNTER_START", 1084, "Onyxia", 9, 40)
wow.advance(42)
Tracker.Refresh()
lines = Tracker.Lines()
expectTrue("Kampf: Markierung", lines:find("!|r", 1, true) ~= nil)
expectTrue("Kampf: Versuchszeit 42s", lines:find(addon.Format.Duration(42), 1, true) ~= nil)

wow.fire("ENCOUNTER_END", 1084, "Onyxia", 9, 40, 0)
lines = Tracker.Lines()
expect("Wipe: Markierung weg", lines:find("!|r", 1, true), nil)
expectTrue("Wipe: 1 Wipe", lines:find(string.format(L.DUNGEON_RUN_WIPES, 1), 1, true) ~= nil)
wow.fire("ENCOUNTER_START", 1084, "Onyxia", 9, 40)
wow.fire("ENCOUNTER_END", 1084, "Onyxia", 9, 40, 0)
expectTrue("zweiter Wipe", Tracker.Lines():find(string.format(L.DUNGEON_RUN_WIPES, 2), 1, true) ~= nil)

-- Knöpfe
local buttons = Tracker.Buttons()
buttons.recap._scripts.OnClick(buttons.recap)
expectTrue("Recap-Knopf", addon.DungeonRecapWindow.IsShown())
buttons.runs._scripts.OnClick(buttons.runs)
expectTrue("Lauf-Knopf", addon.InstanceRunWindow.IsShown())
buttons.guide._scripts.OnClick(buttons.guide)
expectTrue("Guide-Knopf", addon.DungeonGuideWindow.IsShown())
expect("keine Fehler", #wow.errors, 0)
