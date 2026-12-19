-- Rend-Event im Oberen Schwarzfels (WoW Forever): Beginn durch Nefarius' Ruf, Wellenzähler über Kämpfe >= 15 s,
-- Ende mit ENCOUNTER_START 3063, Dauern kontoweit, Zeile im Tracker.
local Rend = addon.RendEvent
local Tracker = addon.InstanceRunTracker

wow.login({ level = 60, xp = 0, xpMax = 100000 })
wow.state.instance = { name = "Obere Schwarzfelsspitze", type = "party", difficulty = 1, mapID = 229, maxPlayers = 5 }
wow.fire("PLAYER_ENTERING_WORLD")
expect("kein Event vor dem Ruf", Rend.State(), nil)

wow.fire("CHAT_MSG_MONSTER_YELL", "Text", wow.SECRET)
expect("geheimer Sprecher ignoriert", Rend.State(), nil)
wow.fire("CHAT_MSG_MONSTER_YELL", "Text", "Ein anderer")
expect("anderer Sprecher ignoriert", Rend.State(), nil)

wow.fire("CHAT_MSG_MONSTER_YELL", "Mein Plan ...", "Lord Victor Nefarius")
wow.advance(5)
expectTrue("Event läuft", Rend.State().running)
expect("Welle 1", Rend.State().wave, 1)

local function fight(seconds)
  wow.fire("PLAYER_REGEN_DISABLED")
  wow.advance(seconds)
  wow.fire("PLAYER_REGEN_ENABLED")
  wow.advance(3)
end
fight(20)
expect("Welle 2 nach erster Welle", Rend.State().wave, 2)
fight(8)
expect("Nachzügler zählt nicht", Rend.State().wave, 2)
for _ = 1, 6 do fight(20) end
expect("Welle gedeckelt bei 7", Rend.State().wave, 7)

Tracker.Refresh()
expectTrue("Tracker-Zeile mit Welle", Tracker.Lines():find("Welle 7/7", 1, true) ~= nil)

wow.fire("CHAT_MSG_MONSTER_YELL", "noch mal", "Lord Victor Nefarius")
local elapsed = Rend.State().elapsed
wow.fire("ENCOUNTER_START", 3063, "Rend", 1, 5)
local state = Rend.State()
expectTrue("beendet", not state.running and state.finished ~= nil)
expectNear("Dauer gespeichert", addon.db.rendEventTimes[1], elapsed, 1)
expectNear("Durchschnitt", Rend.Average(), elapsed, 1)
expectNear("Bestzeit", Rend.Best(), elapsed, 1)
wow.fire("CHAT_MSG_MONSTER_YELL", "Euer Sieg ...", "Lord Victor Nefarius")
expectTrue("kein Neustart nach Rend", not Rend.State().running)

wow.state.instance = nil
wow.fire("PLAYER_ENTERING_WORLD")
expect("Verlassen verwirft das Event", Rend.State(), nil)
expect("Dauer bleibt", #addon.db.rendEventTimes, 1)
expect("keine Fehler", #wow.errors, 0)
