-- LT-816: zwei Flügel in einer Kopie, Recap eines abgebrochenen Laufs, Tracker-Ziel bei später Schwierigkeit,
-- Bestzeit je Aktualisierung nur einmal, Zurücksetzen neben der Boss-Leiche, Rend-Event über /reload, Blackrock-Klick.
local L = addon.L
local Runs, Bosses, Tracker = addon.InstanceRuns, addon.InstanceBosses, addon.InstanceRunTracker
local Window, Rend = addon.DungeonRecapWindow, addon.RendEvent
local RIVENDARE, BALNAZZAR, WYRMTHALAK = 484, 478, 275
local STRAT = { name = "Stratholme", type = "party", difficulty = 1, mapID = 329, maxPlayers = 5 }
local DM = { name = "Die Todesminen", type = "party", difficulty = 1, mapID = 36, maxPlayers = 5 }
local UBRS = { name = "Schwarzfelsspitze", type = "party", difficulty = 1, mapID = 229, maxPlayers = 5 }

local function enter(instance)
  wow.state.instance = instance
  wow.fire("PLAYER_ENTERING_WORLD")
end
local function fight()
  wow.fire("PLAYER_REGEN_DISABLED")
  wow.fire("PLAYER_REGEN_ENABLED")
end
local function fresh(instance)
  enter(nil)
  wow.advance(31 * 60)
  enter(instance)
  fight()
  return addon.Instances.GetCurrentRun()
end
local function boss(id) wow.fire("ENCOUNTER_END", id, "B", 1, 5, 1) end

wow.login({ level = 60, xp = 0, xpMax = 0 })

-- Zwei Flügel: Untote (in der Liste später) zuerst, dann die lebende Seite
fresh(STRAT)
wow.advance(2000)
boss(BALNAZZAR)
local honest = addon.Instances.GetCurrentRun()
local run = fresh(STRAT)
wow.advance(1500)
boss(RIVENDARE)
local undead = Bosses.Wing(run)
wow.advance(1200)
boss(BALNAZZAR)
expect("zuerst beendeter Flügel zählt", Bosses.Wing(run), undead)
expect("Zeit dieses Flügels", Runs.Seconds(run), 1500)
expectTrue("anderer Flügel als beim Vergleichslauf", undead ~= Bosses.Wing(honest))
enter(nil)
local records = addon.History.GetInstanceLog(addon.characterKey)
expectTrue("ehrlicher Lauf bleibt Bestzeit", Runs.BestMarker(records)(2))

-- Gelernt wird nach dem Endboss nichts mehr (nächster Flügel)
fresh(STRAT)
local done = 0
addon.InstanceBosses.OnCompleted(function() done = done + 1 end)
boss(RIVENDARE)
wow.fire("UNIT_DIED", "Creature-0-1-329-1-99002-00001")
boss(BALNAZZAR)
expect("zweiter Flügel meldet keinen Abschluss", done, 1)
expect("Mob des zweiten Flügels nicht gelernt", LevelTimerStatsDB.instanceWings.npcs[329][99002], nil)

-- Schwierigkeit steht erst nach dem Betreten fest: der Tracker holt den Vergleich nach
local list = Bosses.List(36, 1)
fresh(DM)
for _, id in ipairs(list) do
  wow.advance(100)
  boss(id)
end
enter(nil)
wow.advance(31 * 60)
enter({ name = DM.name, type = "party", difficulty = 0, mapID = 36, maxPlayers = 5 })
fight()
Tracker.Refresh()
wow.state.instance = DM
wow.fire("ZONE_CHANGED_NEW_AREA")
Tracker.Refresh()
local early = Tracker.Lines()
enter(nil)
wow.advance(31 * 60)
fresh(DM)
Tracker.Refresh()
expect("Tracker nach spätem Schwierigkeitsgrad wie beim direkten Betreten", early, Tracker.Lines())

-- Endboss gefallen, noch drinnen: der Recap sagt abgeschlossen
fresh(DM)
for _, id in ipairs(list) do boss(id) end
Window.Show()
expectTrue("offener beendeter Lauf abgeschlossen", Window.Parts().info:GetText():find(L.DUNGEON_RUNS_STATUS_DONE, 1, true))
fresh(STRAT)
fresh(DM)

-- Abgebrochener Lauf im offenen Recap: kein Vorsprung, nicht "Abgeschlossen"
boss(list[1])
wow.advance(3)
Window.Show()
enter(nil)
wow.advance(31 * 60)
enter(STRAT)
wow.update(3)
local parts = Window.Parts()
expect("kein Abstand", parts.delta:GetText(), "")
expectTrue("nicht abgeschlossen", not parts.info:GetText():find(L.DUNGEON_RUNS_STATUS_DONE, 1, true))

-- Bestzeit je Instanz nur einmal gesucht
local log = addon.character.instanceLog
for i = 1, 200 do
  log[#log + 1] = { time = i, name = "Halle", mapID = 36, difficultyID = 1, seconds = 2000, xp = 0,
    counters = {}, bosses = table.concat(list, ",") }
end
local calls, same = 0, Runs.SameInstance
Runs.SameInstance = function(a, b)
  calls = calls + 1
  return same(a, b)
end
addon.InstanceRunWindow.Show()
calls = 0
addon.InstanceRunWindow.SetTab("bosses")
expectTrue("keine Suche je Zeile: " .. calls, calls < 2000)
Runs.SameInstance = same

-- Zurücksetzen neben der toten Boss-Leiche
enter(nil)
wow.advance(31 * 60)
enter(UBRS)
boss(WYRMTHALAK)
wow.state.units.target = { name = Bosses.Name(WYRMTHALAK), dead = true }
local isDead = UnitIsDead
UnitIsDead = function(unit) return unit == "target" or isDead(unit) end
addon.Instances.ResetCurrent()
wow.advance(2)
wow.update(2)
expect("Leiche zählt nicht erneut", addon.Instances.GetCurrentRun().bosses, nil)
UnitIsDead = isDead
wow.state.units.target = nil

-- Rend-Event über /reload: Beginn bleibt
fresh(UBRS)
wow.fire("CHAT_MSG_MONSTER_YELL", "a", "Lord Victor Nefarius")
wow.advance(300)
wow.logout()
wow.advance(20)
wow.login()
wow.fire("PLAYER_ENTERING_WORLD", false, true)
wow.fire("CHAT_MSG_MONSTER_YELL", "b", "Lord Victor Nefarius")
expectNear("Zeit seit dem ersten Ruf", Rend.State() and Rend.State().elapsed, 320, 2)
-- zu lange weg: keine Messung, auch nicht ab dem nächsten Ruf
wow.logout()
wow.advance(10 * 60)
wow.login()
wow.fire("PLAYER_ENTERING_WORLD", true, false)
wow.fire("CHAT_MSG_MONSTER_YELL", "c", "Lord Victor Nefarius")
wow.fire("ENCOUNTER_START", 3063, "Rend", 1, 5)
expect("keine falsche Zeit gespeichert", #addon.db.rendEventTimes, 0)

-- Geteilter Schwarzfels-Eingang: der Rechtsklick erreicht beide Instanzen
enter(nil)
WorldMapFrame = WorldMapFrame or CreateFrame("Frame")
local canvas = CreateFrame("Frame")
canvas:SetSize(1000, 600)
WorldMapFrame.GetCanvas = function() return canvas end
WorldMapFrame.GetMapID = function() return 1427 end
WorldMapFrame.OnMapChanged = function() end
addon.Set("dungeonEntrances", true)
wow.update(1)
local shown = {}
addon.DungeonQuestHints.ShowInstance = function(mapID)
  shown[#shown + 1] = mapID
  return true
end
local pin = LevelTimerDungeonEntrances:GetChildren()
pin:GetScript("OnMouseUp")(pin, "RightButton")
pin:GetScript("OnMouseUp")(pin, "RightButton")
expect("Spitze, dann Tiefen", table.concat(shown, ","), "229,230")
expect("keine Fehler", wow.errors[1], nil)
