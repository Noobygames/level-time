-- Roadmap 483 in WoW Forever: Bossliste aus ns.BossData, Kill über ENCOUNTER_END
local Bosses = addon.InstanceBosses

wow.login({ level = 20, xp = 0, xpMax = 100000 })
wow.state.instance = { name = "Die Todesminen", type = "party", difficulty = 1, mapID = 36, maxPlayers = 5 }
wow.fire("PLAYER_ENTERING_WORLD")
local run = addon.Instances.GetCurrentRun()
local list = Bosses.List(36, 1)
expectTrue("Forever kennt die Bosse", list ~= nil and #list > 0)
wow.fire("ENCOUNTER_END", list[1], "Boss", 1, 5, 1)
expect("Kill gezählt", Bosses.ProgressText(run), "1/7")  -- 8 Bosse, Miner Johnson ist Rar

-- Encounter-Aliase: alte Encounter-ID (Todesminen 162 = Sneed 2742) zählt für den Listeneintrag
expect("Alias-Name", Bosses.Name(162), Bosses.Name(2742))
expect("Name eines Bosses ohne BossData-Eintrag", Bosses.Name(277), "Solakar Flamewreath")
wow.fire("ENCOUNTER_END", 162, "Sneed", 1, 5, 1)
expect("Alias zählt zum Fortschritt", Bosses.ProgressText(run), "2/7")
expect("als Listeneintrag gespeichert", run.bosses, list[1] .. ",2742")
expect("Split zum Alias-Kill", addon.InstanceRuns.Splits(run)[2742] ~= nil, true)
wow.fire("ENCOUNTER_END", 2742, "Sneed", 1, 5, 1)
expect("Alias und Listen-ID zählen einmal", Bosses.ProgressText(run), "2/7")
expect("Rar-Boss der Todesminen (Miner Johnson) zählt nicht", Bosses.IsRare(3676), true)

-- LT-267: Forever hat keinen Kampflog-Abruf; UNIT_DIED(unitGUID) zählt den Boss über seine NPC-ID (ns.BossNpcs)
expect("Forever: kein Kampflog-Abruf", addon.Client.CombatLogEventInfo, nil)
expect("Fallback über das Event UNIT_DIED", Bosses.DeathSource(), "unit_died")
local viaDeath
for _, id in ipairs(list) do
  if id ~= list[1] and id ~= 2742 and not Bosses.IsRare(id) and Bosses.NpcID(id) then viaDeath = id break end
end
wow.fire("UNIT_DIED", "Creature-0-1-36-1-" .. Bosses.NpcID(viaDeath) .. "-00001")
expect("Kill über UNIT_DIED", Bosses.ProgressText(run), "3/7")
expect("letztes Event", Bosses.LastEvent().source, "died")
wow.fire("UNIT_DIED", "Player-1-0000ABCD")
wow.fire("UNIT_DIED", wow.SECRET)
expect("Spieler und geheime GUIDs zählen nicht", Bosses.ProgressText(run), "3/7")

-- Roadmap 493: optionale Rar-Bosse (Versunkene Stadt: Urtümlicher Elementar 3511) zählen nicht zum Fortschritt und
-- sind nie Endboss; abgeschlossen ist der Lauf, wenn der Endboss fällt
expectTrue("3511 ist ein Rar-Boss", Bosses.IsRare(3511))
expectTrue("Endboss kein Rar-Boss", not Bosses.IsRare(3479))
expect("Endboss der Versunkenen Stadt", Bosses.EndBoss(Bosses.List(2970, 1)), 3479)
-- Zul'Farrak: übliche Laufreihenfolge statt OrderIndex, Ukorz bleibt Endboss, obwohl Gahz'rilla am Ende steht
expect("ZF beginnt mit Antu'sul", Bosses.List(209, 1)[1], 595)
expect("ZF: Velratha als vorletzter", Bosses.List(209, 1)[7], 593)
expect("ZF endet mit Gahz'rilla", Bosses.List(209, 1)[8], 594)
expect("ZF: Endboss Ukorz", Bosses.EndBoss(Bosses.List(209, 1)), 600)
wow.state.instance = { name = "Versunkene Stadt", type = "party", difficulty = 1, mapID = 2970, maxPlayers = 5 }
wow.fire("PLAYER_ENTERING_WORLD")
run = addon.Instances.GetCurrentRun()
expect("ohne Kill: 0/5", Bosses.ProgressText(run), "0/5")
wow.fire("ENCOUNTER_END", 3511, "Rar", 1, 5, 1)
expect("Rar-Boss zählt nicht zum Fortschritt", Bosses.ProgressText(run), "0/5")
expect("ein Rar-Boss besiegt", Bosses.RaresKilled(run), 1)
for _, id in ipairs({ 3474, 3475, 3476, 3478 }) do wow.fire("ENCOUNTER_END", id, "Boss", 1, 5, 1) end
expectTrue("ohne Endboss nicht abgeschlossen", not addon.InstanceRuns.IsCompleted(run))
wow.fire("ENCOUNTER_END", 3479, "Boss", 1, 5, 1)
expect("alle nötigen Bosse", Bosses.ProgressText(run), "5/5")
expectTrue("abgeschlossen", addon.InstanceRuns.IsCompleted(run))
-- Rare ohne Encounter (Gill, NPC 264177): Erkennung über die NPC-ID, Name beim Kill, nie Fortschritt
wow.advance(30)
wow.fire("UNIT_DIED", "Creature-0-1-2970-1-99999-0")
expect("unbekannte NPC-ID ist kein Rare", run.rares, nil)
-- Name über die noch sichtbare Einheit (UnitTokenFromGUID)
wow.state.units.target = { guid = "Creature-0-1-2970-1-264177-00001", name = "Kiemling" }
wow.fire("UNIT_DIED", "Creature-0-1-2970-1-264177-00001")
wow.fire("UNIT_DIED", "Creature-0-1-2970-1-264177-00001")
wow.state.units.target = nil
local rares = Bosses.Rares(run)
expect("ein Rare eingetragen (einmal)", #rares, 1)
expect("Rare: NPC-ID", rares[1].npcID, 264177)
expect("Rare: Name beim Kill", rares[1].name, "Kiemling")
expect("Rare: englischer Rückfall-Name", Bosses.RareNpcName(2970, 260468), "\"Pyromancer\" Braxton")
expect("Rare zählt nicht zum Fortschritt", Bosses.ProgressText(run), "5/5")
expect("Rar-Boss und Rare", Bosses.RaresKilled(run), 2)
expect("Rare verschieben", Bosses.ShiftRares("264177:5:Gill;264172:7", 10), "264177:15:Gill;264172:17")
addon.InstanceRunWindow.Show()
local parts = addon.InstanceRunWindow.Parts()
expectTrue("Kachel Bosse: +2 Rar", parts.tiles[1].value:GetText():find(string.format(addon.L.DUNGEON_RUNS_RARES, 2), 1, true) ~= nil)
expectTrue("Bosstabelle zeigt den Rare", parts.bossRows[7].cells[1]:GetText():find("Kiemling", 1, true) ~= nil)
expect("Rare-Porträt über die NPC-ID", parts.bossRows[7].portrait.npcID, 264177)
expect("Forever-Boss mit Porträt", parts.bossRows[1].portrait.npcID, addon.InstanceBosses.NpcID(3474))
expectTrue("Forever-Boss hat NPC-ID", addon.InstanceBosses.NpcID(3474) ~= nil)
expectTrue("Bosstabelle markiert den Rar-Boss", parts.bossRows[3].cells[1]:GetText():find(addon.L.DUNGEON_RUNS_RARE_TAG, 1, true) ~= nil)
addon.InstanceRunTracker.Refresh()
local trackerBody = addon.InstanceRunTracker.Lines()
expectTrue("Tracker zeigt den Rare", trackerBody:find("Kiemling", 1, true) ~= nil)
expectTrue("Tracker markiert Rare", select(2, trackerBody:gsub(addon.L.DUNGEON_RUNS_RARE_TAG, "")) >= 2)

-- Bosse "alle Schwierigkeiten" (DifficultyID 0) gehören mit in die Liste der Schwierigkeit
expect("Tiefschwarze Grotte: 7 Bosse", #Bosses.List(48, 1), 7)
expect("Tiefschwarze Grotte: Endboss Aku'mai", Bosses.EndBoss(Bosses.List(48, 1)), 2910)
expect("Alcaz: Endboss Blazeroar trotz Inquisitor am Schluss", Bosses.EndBoss(Bosses.List(2994, 1)), 3409)
expect("Gnomeregan: 5 Bosse", #Bosses.List(90, 1), 5)
expect("Tempel von Atal'Hakkar: Endboss Schatten von Eranikus", Bosses.EndBoss(Bosses.List(109, 1)), 3584)
expect("Stratholme vor dem ersten Kill: Skul zuerst", Bosses.List(329, 1)[1], 2799)

-- Flügel: Stratholme Lebend endet mit Balnazzar, Fortschritt über den Flügel; optionaler Malown legt den Flügel fest
wow.state.instance = { name = "Stratholme", type = "party", difficulty = 1, mapID = 329, maxPlayers = 5 }
wow.fire("PLAYER_ENTERING_WORLD")
run = addon.Instances.GetCurrentRun()
expect("vor dem ersten Kill: ganze Liste", Bosses.ProgressText(run), "0/12")
wow.fire("ENCOUNTER_END", 2798, "Postmaster Malown", 1, 5, 1)
expectTrue("Malown ist kein Endboss", not addon.InstanceRuns.IsCompleted(run))
expect("Fortschritt im Flügel", Bosses.ProgressText(run), "0/6")
-- Echte Rare (Skul) erst nach dem Kill im Tracker; der Tracker zeigt nur den nächsten Boss und besiegte Rare
local function trackerShows(id)
  addon.InstanceRunTracker.Refresh()
  return addon.InstanceRunTracker.Lines():find(Bosses.Name(id), 1, true) ~= nil
end
expectTrue("Skul ist ein echter Rare", Bosses.IsRareSpawn(2799))
expectTrue("Tracker ohne ungetöteten Skul", not trackerShows(2799))
expectTrue("ungetöteter Ezra Grimm (nicht der nächste) steht nicht im Tracker", not trackerShows(2797))
wow.fire("ENCOUNTER_END", 2799, "Skul", 1, 5, 1)
expectTrue("Tracker zeigt getöteten Skul", trackerShows(2799))
wow.fire("ENCOUNTER_END", 478, "Balnazzar", 1, 5, 1)
expectTrue("Balnazzar schließt Lebend ab", addon.InstanceRuns.IsCompleted(run))
expectTrue("Baron Totenschwur ist Endboss", Bosses.IsEndBoss(run, 484))

-- Bestzeit je Route (Roadmap 322): ein Lauf durch den untoten Flügel vergleicht nicht mit dem lebenden
local STRATHOLME = wow.state.instance
local livingWing = Bosses.Wing(run)
expectTrue("Flügel des Laufs", livingWing ~= nil)
wow.state.instance = { name = "Die Todesminen", type = "party", difficulty = 1, mapID = 36, maxPlayers = 5 }
wow.fire("PLAYER_ENTERING_WORLD")
wow.state.instance = STRATHOLME
wow.fire("PLAYER_ENTERING_WORLD")
run = addon.Instances.GetCurrentRun()
wow.fire("ENCOUNTER_END", 484, "Baron Rivendare", 1, 5, 1)
expectTrue("anderer Flügel", Bosses.Wing(run) ~= livingWing)
local records = addon.History.GetInstanceLog(addon.characterKey)
expect("keine Bestzeit aus dem anderen Flügel", addon.InstanceRuns.Reference(records, 1, addon.InstanceRuns.BEST), nil)
wow.state.instance = { name = "Die Todesminen", type = "party", difficulty = 1, mapID = 36, maxPlayers = 5 }
wow.fire("PLAYER_ENTERING_WORLD")
wow.state.instance = STRATHOLME
wow.fire("PLAYER_ENTERING_WORLD")
wow.fire("ENCOUNTER_END", 478, "Balnazzar", 1, 5, 1)
records = addon.History.GetInstanceLog(addon.characterKey)
local best = addon.InstanceRuns.Reference(records, 1, addon.InstanceRuns.BEST)
expectTrue("Bestzeit aus demselben Flügel", best ~= nil and Bosses.Wing(best) == livingWing)
-- Gemerktes "abgeschlossen"/Flügel folgt Änderungen der Bosse desselben Laufs
local savedBosses = best.bosses
expectTrue("Bestlauf abgeschlossen", addon.InstanceRuns.IsCompleted(best))
best.bosses = nil
expectTrue("ohne Bosse nicht mehr abgeschlossen", not addon.InstanceRuns.IsCompleted(best))
best.bosses = savedBosses
expectTrue("Bosse zurück: wieder abgeschlossen", addon.InstanceRuns.IsCompleted(best))
expect("keine Lua-Fehler", #wow.errors, 0)
