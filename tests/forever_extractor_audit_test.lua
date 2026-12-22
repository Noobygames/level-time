-- Level Time Data Extractor (LT-822): Funde des Audits - mehrere Rückgaben, Proben, Boss-Mitschnitt, Checkliste, Sammler
local X = wow.loadExtractor()
local CheckList, DebugLog = X.CheckList, X.DebugLog

local function lines() return LevelTimerBossLog.lines end
local function matching(kind, text)
  local found = {}
  for _, line in ipairs(lines()) do
    if line:find('"k":"' .. kind .. '"', 1, true) and (not text or line:find(text, 1, true)) then found[#found + 1] = line end
  end
  return found
end
local function logged(pattern)
  local found
  for _, line in ipairs(LevelTimerDebugLog.lines) do
    if line:find(pattern, 1, true) then found = line end
  end
  return found or ""
end
local function has(line, text) return line:find(text, 1, true) ~= nil end
local function check(name)
  SlashCmdList.LEVELTIMER("debug check " .. name)
  return logged('"name":"' .. name .. '"')
end

wow.login()
SlashCmdList.LEVELTIMER("debug on")

-- 1: Aufrufe mit mehreren Rückgaben
C_QuestLog.GetNumQuestLogEntries = function() return 1, 1 end
C_QuestLog.GetInfo = function() return { questID = 101, title = "Wolfsjagd" } end
expectTrue("Questlog trotz zwei Rückgaben", has(check("quest.log"), "Wolfsjagd"))
C_QuestLog.GetNumQuestLogEntries, C_QuestLog.GetInfo = nil, nil
GetNumQuestLogEntries = function() return 1, 1 end
GetQuestLogTitle = function() return "Alte Quest" end
expectTrue("Questlog (alte API) trotz zwei Rückgaben", has(check("quest.log"), "Alte Quest"))
C_Map = C_Map or {}
local oldChildren, oldLevels = C_Map.GetMapChildrenInfo, C_Map.GetMapLevels
C_Map.GetMapChildrenInfo = function() return { { mapID = 1411, name = "Durotar" } } end
C_Map.GetMapLevels = function() return 1, 10, 0, 0 end
expectTrue("Zonen mit Stufen", has(check("LT252.map.zoneLevels"), '"withLevels":2'))
C_Map.GetMapChildrenInfo, C_Map.GetMapLevels = oldChildren, oldLevels
wow.state.units.target = { name = "Gorak", surname = "Sturmhand", guid = "Player-1-00000009", isPlayer = true }
expectTrue("Ziel erkannt", has(check("329.social.target"), '"name":"Gorak"'))
wow.state.units.target = nil

GetTrainerServiceInfo = function() return "Heldenhafter Stoß", "used", 132282, 1 end
GetNumTrainerServices = function() return 1 end
GetTrainerServiceLevelReq = function() return 1 end
GetTrainerServiceCost = function() return 100 end
IsTrainerServiceLearnSpell = function() return true, false end
GetTrainerServiceSkillReq = function() return "Schmieden", 50, true end
wow.state.units.npc = { name = "Ausbilder", guid = "Creature-0-1-2-3-914-0000000001" }
wow.fire("TRAINER_SHOW")
wow.runTimers()
local trainer = check("LT553.trainer.kind")
expectTrue("Lehrerzeile: einzelne Rückgaben", has(trainer, '"learnSpell":"true"') and has(trainer, '"petSpell":"false"'))

-- 4: ENCOUNTER_END der Beute-Probe ohne Versatz
GetNumLootItems = function() return 1 end
GetLootSlotType = function() return 3 end
GetLootSlotInfo = function() return 134000, "Abzeichen", 2, 1900, 1 end
GetLootSourceInfo = function() return "Creature-0-1-2-3-10184-0000000001", 2 end
wow.fire("ENCOUNTER_END", 1084, "Onyxia", 3, 40, 1)
local loot = check("loot.current")
expectTrue("Währungsquelle mit NPC und Menge", has(loot, '"npcId":10184') and has(loot, '"quantity":2'))
expectTrue("letzter Bosskampf richtig gelesen", has(loot, '"id":1084') and has(loot, '"name":"Onyxia"')
  and has(loot, '"success":1'))

-- 6: Bosskill-Prüfungen, wenn der Kampf vor dem Kill-Ereignis endet
wow.fire("PLAYER_REGEN_ENABLED")  -- Merker aus dem Kill oben abarbeiten
wow.advance(30)  -- der Kill oben ist ein anderer
local runs = 0
DebugLog.AddCheck("LT822.bossKill", function() runs = runs + 1 return runs end, { trigger = "bossKill", minSeconds = 0 })
wow.fire("PLAYER_REGEN_ENABLED")
wow.fire("ENCOUNTER_END", 1084, "Onyxia", 3, 40, 1)
wow.fire("BOSS_KILL", 1084, "Onyxia")
expect("Prüfung sofort, nur einmal", runs, 1)

-- 9: halb getippte Notiz bleibt stehen
CheckList.Show()
local function noteRow()
  return wow.findFrame(function(frame) return rawget(frame, "note") ~= nil and frame.id == "LT-708" end)
end
local row = noteRow()
row.toggle:GetScript("OnClick")(row.toggle)
row = noteRow()
row.note:SetText("halb getippt")
CheckList.Fire("afterCombat")
expect("Notiz bleibt nach neuem Aufbau", noteRow().note:GetText(), "halb getippt")

-- 8: Checklisten-IDs sind eindeutig
local ids, double = {}, {}
for _, entry in ipairs(X.CheckListData.entries or X.CheckListData) do
  if ids[entry.id] then double[#double + 1] = entry.id end
  ids[entry.id] = true
end
expect("doppelte Checklisten-IDs", table.concat(double, ","), "")

-- 12: von einem Mitspieler geteilte Quest ist kein Gegenstands-Start
wow.state.units.questnpc = { name = "Gorak", surname = "Sturmhand", guid = "Player-1-00000009", isPlayer = true }
GetQuestID = function() return 555 end
GetTitleText = function() return "Geteilt" end
wow.fire("QUEST_DETAIL", 0)
local quest = LevelTimerExtractorDB.quests and LevelTimerExtractorDB.quests[555]
expect("geteilte Quest ohne Startquelle", quest and quest.starts, nil)
wow.state.units.questnpc = nil

-- 2, 3, 7: Boss-Mitschnitt
wow.state.instance = { name = "Naxxramas", type = "raid", mapID = 533, difficulty = 3, maxPlayers = 40 }
wow.fire("PLAYER_ENTERING_WORLD")
wow.state.inRaid, wow.state.groupSize = true, 2
local oldInRaid = IsInRaid
IsInRaid = function() return true end
wow.state.units.raid1 = { name = "Test", guid = "Player-1-00000001", isPlayer = true }
wow.state.units.raid2 = { name = "Zweiter", guid = "Player-1-00000002", isPlayer = true }
wow.fire("ENCOUNTER_START", 1107, "Anub'Rekhan", 3, 40)
local function gift(unit)
  wow.fire("UNIT_AURA", unit, { addedAuras = { { spellId = 28787, name = "Gift", applications = 1, isHarmful = true } } })
end
gift("player")
gift("raid1")
gift("raid2")
expect("eine Zeile je Welle, eigener Charakter einmal", #matching("aura", '"n":2'), 1)
wow.advance(60)
gift("raid2")
expect("späterer Einzeltreffer zählt 1", #matching("aura", '"n":1'), 1)
-- 5: Wirkzeit eines früheren Ziels geht nicht an das nächste
wow.state.units.target = { name = "A", guid = "Creature-0-1-533-3-11262-0000000010", hostile = true }
wow.fire("UNIT_SPELLCAST_START", "target", "Cast-A", 100, 501)
wow.advance(40)
wow.state.units.target = { name = "B", guid = "Creature-0-1-533-3-12129-0000000011", hostile = true }
wow.fire("PLAYER_TARGET_CHANGED")
wow.fire("UNIT_SPELLCAST_SUCCEEDED", "target", "Cast-B", 101)
local success = matching("cast", '"npc":12129')[1] or ""
expectTrue("Sofortzauber ohne fremde Wirkzeit", has(success, '"ev":"success"') and not has(success, "castTime"))
-- auch ohne Zielwechsel-Ereignis: die eigene castBarID hat keinen Beginn
wow.state.units.target = { name = "A", guid = "Creature-0-1-533-3-11262-0000000010", hostile = true }
wow.fire("UNIT_SPELLCAST_START", "target", "Cast-C", 100, 503)
wow.advance(40)
wow.state.units.target = { name = "C", guid = "Creature-0-1-533-3-12130-0000000012", hostile = true }
wow.fire("UNIT_SPELLCAST_SUCCEEDED", "target", "Cast-D", 101, 504)
wow.state.units.target = nil
local other = matching("cast", '"npc":12130')[1] or ""
expectTrue("fremde castBarID ohne Wirkzeit", has(other, '"ev":"success"') and not has(other, "castTime"))
local dead = UnitIsDeadOrGhost
UnitIsDeadOrGhost = function(unit) return unit == "player" or unit == "raid1" end
wow.update(1)
UnitIsDeadOrGhost = dead
expect("eigener Tod einmal", #matching("death"), 1)
expectTrue("Raidgröße", has(matching("death")[1] or "", '"size":2'))
IsInRaid = oldInRaid
wow.logout()
expect("Schlusszeilen beim Logout", #matching("end", '"reason":"logout"'), 2)

-- 11: Boss-ID aus dem Ziel vor dem Pull
wow.state.units.target = { name = "Onyxia", guid = "Creature-0-1-533-3-10184-0000000001", level = 63 }
wow.fire("PLAYER_TARGET_CHANGED")
wow.fire("ENCOUNTER_START", 1084, "Onyxia", 3, 40)
wow.state.units.target.guid = wow.SECRET
wow.fire("ENCOUNTER_END", 1084, "Onyxia", 3, 40, 1)
local encounter = LevelTimerExtractorDB.instances[533].encounters[1084]
expect("Boss-NPC vom Ziel vor dem Pull", encounter.npcs[10184], 1)

-- Kleinigkeiten: POI-Zeile nicht je Restsekunde, laufende Uhr ist ein Layout-Befund
local seconds = 100
C_AreaPoiInfo = { GetAreaPOIForMap = function() return { 5 } end,
  GetAreaPOIInfo = function() return { name = "Turm", textureIndex = 9 } end,
  GetAreaPOISecondsLeft = function() seconds = seconds - 1 return seconds end }
C_Map.GetBestMapForUnit = function() return 1459 end
wow.state.instance = { name = "Alteractal", type = "pvp", mapID = 30 }
wow.fire("PLAYER_ENTERING_WORLD")
wow.fire("AREA_POIS_UPDATED")
wow.fire("AREA_POIS_UPDATED")
expect("POI-Zeile einmal", #matching("bg_poi"), 1)

expect("keine Lua-Fehler", #wow.errors, 0)
