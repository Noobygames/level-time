-- Roadmap 493: Dungeon- und Raid-Runs in Classic Era: Splits je Boss, Gruppe, Geld und Quests im Journal, Bestzeit
-- als Vergleich, Chat "neue Bestzeit", Live-Tracker und Run-Fenster
local Instances = addon.Instances
local Runs = addon.InstanceRuns
local Stats = addon.Stats
local L = addon.L

local DEADMINES = { name = "Die Todesminen", type = "party", difficulty = 1, mapID = 36, maxPlayers = 5 }
local SHADOWFANG = { name = "Burg Schattenfang", type = "party", difficulty = 1, mapID = 33, maxPlayers = 5 }

local function enter(instance)
  wow.state.instance = instance
  wow.fire("PLAYER_ENTERING_WORLD")
end

local function printedContains(from, text)
  for i = from + 1, #wow.printed do
    if wow.printed[i]:find(text, 1, true) then return true end
  end
  return false
end

wow.login({ level = 20, xp = 0, xpMax = 100000 })
wow.state.groupSize = 3
enter(DEADMINES)
wow.state.groupSize = 5
local run = Instances.GetCurrentRun()
wow.advance(100)
wow.fire("ENCOUNTER_END", 2741, "Rhahk'Zor", 1, 5, 1)
wow.advance(200)
addon.Journal.AddKill("pve", "Edwin van Cleef", "elite", 300)
Stats.Increment(Stats.MONEY_EARNED, 500)
Stats.Increment(Stats.QUESTS, 2)
-- LT-495: Schalter aus: keine Abschlusszeile im Chat
addon.Set("instanceCompletedChat", false)
local printedBefore = #wow.printed
wow.fire("ENCOUNTER_END", 2747, "Edwin van Cleef", 1, 5, 1)
expect("Splits je Boss", run.splits, "100,300")
expectTrue("Schalter aus: keine Abschlusszeile", not printedContains(printedBefore, run.name))
addon.Set("instanceCompletedChat", true)
expect("größte Gruppe", run.groupSize, 5)
expectTrue("erster Lauf: keine neue Bestzeit", not printedContains(printedBefore, L.DUNGEON_RUN_NEW_BEST))
expect("Split je Boss gelesen", Runs.Splits(run)[2747], 300)

-- Andere Instanz beendet den Lauf: Journal mit Splits, Geld, Quests, Gruppe. Nach dem Endboss noch zwei Minuten
-- in der Instanz: die Laufzeit endet trotzdem beim Kill (LT-488)
wow.advance(120)
enter(SHADOWFANG)
local log = addon.character.instanceLog
local first = log[#log]
expect("Journal: Zeit bis zum Verlassen", first.seconds, 420)
expect("Laufzeit endet beim Endboss", Runs.Seconds(first), 300)
expect("Journal: Splits", first.splits, "100,300")
expect("Journal: Geld", first.counters.money, 500)
expect("Journal: Quests", first.counters.quests, 2)
expect("Journal: Gruppe", first.groupSize, 5)
expectTrue("erster Lauf abgeschlossen", Runs.IsCompleted(first))

-- Zeilen-Tooltip im Verlauf: Zeit bis zum Kill je Boss
local tooltip = table.concat(Runs.TooltipLines(first), " | ")
expectTrue("Tooltip: Zeit bis Boss 1", tooltip:find("Rhahk'Zor  " .. addon.Format.Duration(100), 1, true) ~= nil)

-- Zweiter Lauf schneller: Zeit zählt ab dem ersten Kampf (LT-768), Vergleich mit der Bestzeit, Chat meldet
-- die neue Bestzeit
enter(DEADMINES)
run = Instances.GetCurrentRun()
wow.advance(15)
wow.fire("PLAYER_STARTED_MOVING")
expect("vor dem ersten Kampf: Uhr steht auf 0", Runs.Seconds(addon.History.GetInstanceLog(addon.characterKey)[1]), 0)
wow.fire("PLAYER_REGEN_DISABLED")
wow.fire("PLAYER_REGEN_ENABLED")
wow.advance(5)
wow.fire("PLAYER_REGEN_DISABLED")
expect("erster Kampf gemerkt", run.moveAt, 15)
wow.advance(75)
wow.fire("ENCOUNTER_END", 2741, "Rhahk'Zor", 1, 5, 1)
expect("Split roh ab Betreten", run.splits, "95")
local records = addon.History.GetInstanceLog(addon.characterKey)
expect("Bestzeit = erster Lauf", Runs.Reference(records, 1, Runs.BEST).time, first.time)
expect("letzter Lauf derselben Instanz", Runs.Reference(records, 1, Runs.LAST).time, first.time)

-- Live-Tracker: Abstand zur Bestzeit beim letzten Boss (80 ab der Bewegung gegen 100 Sekunden)
addon.Set("showRunTracker", true)
addon.InstanceRunTracker.Refresh()
local card = addon.InstanceRunTracker.Card()
expectTrue("Tracker in der Instanz sichtbar", card.frame:IsShown())
expectTrue("Tracker zeigt die Bosse", addon.InstanceRunTracker.Lines():find("Rhahk'Zor", 1, true) ~= nil)
expectTrue("Tracker: Split-Balken mit einem Segment je Pflichtboss", addon.InstanceRunTracker.Layout().segments >= 5)
expectTrue("Tracker: Zeit ohne Abstand", not card.frame.time:GetText():find("-20", 1, true))
expectTrue("Tracker zeigt den Abstand ab der Bewegung", select(2, addon.InstanceRunTracker.Lines()):find("-20", 1, true) ~= nil)
-- v3.0.2: X blendet den Tracker für diesen Lauf aus
card.frame.closeButton._scripts.OnClick(card.frame.closeButton)
expect("X: Tracker aus", card.frame:IsShown(), false)
addon.InstanceRunTracker.Refresh()
expect("X: bleibt für diesen Lauf aus", card.frame:IsShown(), false)
-- Porträt des nächsten Bosses (Rhahk'Zor besiegt -> zweiter Boss der Liste) über das Modell
local _, trackerPortrait = addon.InstanceRunTracker.Card()
local nextNpc = addon.InstanceBosses.NpcID(addon.InstanceBosses.List(36, 1)[2])
expectTrue("NPC-ID des nächsten Bosses bekannt", nextNpc ~= nil)
expect("Tracker-Porträt: Modell des nächsten Bosses", trackerPortrait.model._creature, nextNpc)
expectTrue("Tracker-Porträt sichtbar", trackerPortrait:IsShown())

wow.advance(215)  -- roh 310 > 300, ab der Bewegung 295 < 300
printedBefore = #wow.printed
wow.fire("ENCOUNTER_END", 2747, "Edwin van Cleef", 1, 5, 1)
expectTrue("neue Bestzeit gemeldet", printedContains(printedBefore, L.DUNGEON_RUN_NEW_BEST))

-- Wurf in diesem Lauf, selbst gewonnen
local ownName = addon.characterKey:match("^([^-]+)")
addon.Journal.AddRoll({ link = "[Kapitänsmantel]", winner = ownName, ownChoice = "need", ownRoll = 87,
  runStart = run.startedAt })

-- Run-Fenster über /lt runs: offener Lauf vorne, Kacheln, Bosstabelle, Beute
SlashCmdList.LEVELTIMER("runs")
local Window = addon.InstanceRunWindow
expectTrue("Fenster offen", Window.IsShown())
local parts = Window.Parts()
expect("offener Lauf gewählt", parts.selected, run.startedAt)
expect("Kachel Bosse", parts.tiles[1].value:GetText(), "2/7")
-- LT-583: laufender Lauf: nächster Boss "läuft", übrige "-" (nicht "nicht getötet"), keine XP-Spalte ohne XP
expectTrue("laufender Lauf: nächster Boss läuft", parts.bossRows[2].cells[2]:GetText():find(L.DUNGEON_RUNS_STATUS_RUNNING, 1, true) ~= nil)
expectTrue("laufender Lauf: spätere Bosse mit Strich", parts.bossRows[3].cells[2]:GetText():find("-", 1, true) ~= nil
  and not parts.bossRows[3].cells[2]:GetText():find(L.DUNGEON_RUNS_NOT_KILLED, 1, true))
expectTrue("Vergleichszeit im Zeilen-Tooltip", parts.bossRows[1].referenceText ~= false)
-- Kampf: kein Bedienhinweis am Tracker (mehrzeilig, stört im Kampf)
local trackerFrame = addon.InstanceRunTracker.Card().frame
GameTooltip._lines = {}
wow.state.inCombat = true
trackerFrame:GetScript("OnEnter")(trackerFrame)
expect("Tracker im Kampf: kein Tooltip", #GameTooltip._lines, 0)
wow.state.inCombat = false
trackerFrame:GetScript("OnEnter")(trackerFrame)
expectTrue("Tracker außerhalb des Kampfs: Tooltip", #GameTooltip._lines > 0)
expectTrue("Bosstabelle: schneller als die Bestzeit", parts.bossRows[1].cells[3]:GetText():find("-20", 1, true) ~= nil)
expect("Heldenband: Zeit ab der Bewegung", parts.time:GetText(), addon.Format.Duration(295))
expectTrue("Zeitachse: zwei Spuren mit Markern", #parts.tracks == 2 and parts.tracks[1].markers[1]:IsShown())
expect("Porträt Rhahk'Zor (NPC 644)", parts.bossRows[1].portrait.npcID, 644)
expect("Porträt-Modell bekommt die NPC-ID", parts.bossRows[1].portrait.model._creature, 644)
expect("Endboss-Porträt im Kopf: Edwin van Cleef (NPC 639)", parts.endBossPortrait.npcID, 639)
-- Ohne Daten: Symbol statt Modell, ohne Fehler
local CreatureModel = addon.CreatureModel
local portrait = CreatureModel.Create(UIParent, 20)
CreatureModel.Set(portrait, addon.InstanceBosses.NpcID(999999))
expectTrue("ohne NPC-ID: Symbol", portrait.npcID == false and portrait.icon:IsShown() and portrait.model == false)
CreatureModel.Set(portrait, 644)
CreatureModel.Set(portrait, nil)
expectTrue("zurück auf Symbol", portrait.icon:IsShown() and not portrait.model:IsShown())
Window.SetTab("loot")
local lootRow = parts.lootRows[1]
expectTrue("Beute mit Wurf", lootRow.text:GetText():find("[Kapitänsmantel]", 1, true) ~= nil
  and lootRow.result:GetText():find(string.format(L.DUNGEON_RUNS_ROLL_WON, L.LOOT_ROLL_KIND_NEED), 1, true) ~= nil)
Window.SetTab("bosses")

-- Beendet: erste Bewegung im Journal, Bestzeit ab der Bewegung
enter(SHADOWFANG)
expect("Journal: erster Kampf", log[#log].moveAt, 15)
records = addon.History.GetInstanceLog(addon.characterKey)
expectTrue("zweiter Lauf ist Bestzeit", Runs.BestMarker(records)(2))

-- Älterer Lauf über die Liste: XP je Boss aus dem Kill-Journal, Geld-Kachel
Window.Show(addon.characterKey, first.time)
parts = Window.Parts()
expectTrue("Heldenband: Gruppe", parts.info:GetText():find(L.DUNGEON_RUNS_TILE_GROUP .. " 5", 1, true) ~= nil)
local pending = parts.bossRows[2].cells[2]:GetText()
expectTrue("abgeschlossener Lauf: nicht getötet bleibt", pending:find(L.DUNGEON_RUNS_NOT_KILLED, 1, true) ~= nil)
expect("XP von Edwin", parts.bossRows[7].cells[4]:GetText(), "300")
expectTrue("XP-Spalte erscheint wieder nach einem Lauf ohne XP", parts.bossRows[7].cells[4]:IsShown())
Window.SetCompare(Runs.LAST)
Window.SetFilter(Runs.RAID)
expect("Filter Raids: nichts gewählt", Window.Parts().selected, nil)

-- Edit-Modus-Vorschau ohne Lua-Fehler; draußen verschwindet der Tracker
addon.Frames.Preview("dungeonRun")
expectTrue("Lauf-Karte ziehbar ohne Edit-Modus", addon.Frames.Get("dungeonRun").dragWhenUnlocked)
enter(nil)
addon.InstanceRunTracker.Refresh()
expect("keine Lua-Fehler", #wow.errors, 0)
