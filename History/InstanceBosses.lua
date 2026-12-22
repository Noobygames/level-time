-- Boss-Kills je Instanz-Lauf (Roadmap 483): run.bosses = besiegte encounterIDs in Kill-Reihenfolge als Text
-- ("2741,2747"; so passt es als ein Feld in den kompakten Journal-Speicher), run.splits = Laufzeit in ganzen Sekunden je
-- Kill in derselben Reihenfolge ("192,305", Roadmap 493; Auswertung in InstanceRuns.lua). Quelle ENCOUNTER_END(encounterID,
-- encounterName, difficultyID, groupSize, success) mit success = 1; Fallback (falls ein Client das Event bei einem
-- Boss nicht schickt): UNIT_DIED eines Gegners, dessen NPC-ID (ns.BossNpcs) oder Name ein Boss der Instanz ist
-- (Encounter- und NPC-Name sind bei Classic-Dungeonbossen gleich; geheime Namen fallen weg); Quelle ist das Kampflog,
-- in WoW Forever ohne Kampflog-Abruf das Event UNIT_DIED (LT-267).
-- Bossliste je Karte und Schwierigkeit aus ns.BossData (Assist/BossData/<flavor>.lua, DB2 DungeonEncounter),
-- Reihenfolge = OrderIndex (oder ns.InstanceGuide.bossOrder, z.B. Zul'Farrak), der letzte gilt als Endboss, außer ein
-- Boss der Liste steht in ns.InstanceGuide.endBosses (Karten mit Flügeln: siehe unten): fällt er, meldet der Chat "Dungeon
-- abgeschlossen" (mit
-- Karten ohne festen Endboss (ns.InstanceGuide.anyOrderMaps, z.B. Ragefireabgrund): der zuletzt fallende Pflichtboss;
-- "neue Bestzeit", wenn er schneller fiel als im besten abgeschlossenen Lauf derselben Instanz).
-- Boss-Level und optionale Rar-Bosse (nur Forever) aus ns.InstanceGuide.bossLevels/rareBosses
-- (Assist/InstanceData/forever_guide.lua): Rar-Bosse zählen nicht zum Fortschritt ("5/5", eigene Zahl über
-- RaresKilled) und nie als Endboss (Endboss = letzter Boss der Liste, der kein Rar-Boss ist).
-- Flügel einer Karte (nur Forever, ns.InstanceGuide.wings: Stratholme, Düsterbruch, Kloster, Schwarzfelsspitze): jeder
-- Flügel ist eine Bossliste, sein letzter Boss schließt ihn ab; der Fortschritt zählt über den Flügel mit den meisten
-- Kills (vor dem ersten Kill über die ganze Liste), Bosse außerhalb aller Flügel (Event-Bosse) zählen dann nicht mit;
-- ein abgeschlossener Flügel (Endboss besiegt) geht vor. Wing(record) = dieser Flügel (Bestzeit je Route, Roadmap 322).
-- Vor dem ersten Boss-Kill gilt record.wing (Hinweis aus InstanceWings.lua: gelernte Mobs, Gruppensuche-Eintrag, LT-318);
-- ein Boss-Kill geht immer vor (BossWing).
-- Forever-Aliase (ns.InstanceGuide.encounterAliases): ältere und neuere Encounter-IDs desselben Bosses werden auf den
-- Eintrag der Bossliste abgebildet, damit jeder Kill zum Fortschritt und zu den Splits zählt.
-- Rare ohne Encounter (ns.InstanceGuide.rareNpcs): UNIT_DIED (Kampflog oder Event) mit passender NPC-ID in der destGUID; run.rares =
-- "NPC-ID:Sekunden:Name;..." (Name = Einheitenname beim Kill in der Client-Sprache); zählen nur in RaresKilled.
-- Neue Kopie ohne Reset-Meldung (InstanceCopy.lua): der Endboss meldet InstanceCopy.MarkCompleted; stirbt ein Boss, der
-- schon vor dem letzten Betreten fiel (run.unconfirmed.bosses), meldet das InstanceCopy.ReportNewCopy (Lauf wird dort
-- geteilt) und der Kill zählt im neuen Lauf. Ein Boss aus diesem Aufenthalt zählt nie doppelt (ENCOUNTER_END und UNIT_DIED
-- kommen beide).
-- shortcut: Retail hat keine Bossliste (nur die Zahl der Kills), bei Bedarf über das Encounter-Journal nachrüsten.
local _, ns = ...

ns.RegisterDefaults({
  settings = {
    instanceCompletedChat = true,  -- Chatzeile "Dungeon abgeschlossen" nach dem Endboss
  },
})
local L = ns.L

local InstanceBosses = {}
ns.InstanceBosses = InstanceBosses

local SUCCESS = 1
local SEPARATOR = ","
local RARE_SEPARATOR = ";"
local ICON_SIZE = 14
local ICON_DEAD = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull"
local ICON_ALIVE = "Interface\\Icons\\INV_Misc_Head_Dragon_01"
local localeIndex  -- Spalte der Client-Sprache in ns.BossData.locales (unbekannte Sprache: 1 = Englisch)

local sources = { counted = {}, encounterStart = 0, encounterEnd = 0, bossKill = 0 }  -- LT-321 für die Debug-Prüfung
local lastEvent  -- letzte Meldung für die Debug-Prüfung: { source, id, name, success, counted }

local function nameColumn()
  if localeIndex then return localeIndex end
  localeIndex = 1
  for index, locale in ipairs(ns.BossData and ns.BossData.locales or {}) do
    if locale == GetLocale() then localeIndex = index end
  end
  return localeIndex
end

local function guideTable(key)
  return ns.InstanceGuide and ns.InstanceGuide[key]
end

-- Bosse einer Instanz in Reihenfolge ({ encounterID, ... }) oder nil, wenn der Client keine Daten hat
function InstanceBosses.List(mapID, difficultyID)
  local byDifficulty = ns.BossData and mapID and ns.BossData.maps[mapID]
  if not byDifficulty then return nil end
  local order = guideTable("bossOrder")
  return order and order[mapID] or byDifficulty[difficultyID or 0] or byDifficulty[0]
end

-- Gemeinsame ID der Alias-Gruppe eines Bosses (ohne Alias die ID selbst)
local function canonical(encounterID)
  local aliases = guideTable("encounterAliases")
  return aliases and aliases[encounterID] or encounterID
end

-- Gemeldete encounterID auf den Eintrag der Bossliste abbilden (gleiche Alias-Gruppe); ohne Treffer die Gruppen-ID
function InstanceBosses.Normalize(list, encounterID)
  local group = canonical(encounterID)
  for _, id in ipairs(list or {}) do
    if id == encounterID then return id end
  end
  for _, id in ipairs(list or {}) do
    if canonical(id) == group then return id end
  end
  return group
end

-- Name eines Bosses in der Sprache des Clients (nil ohne Daten)
function InstanceBosses.Name(encounterID)
  local allNames = ns.BossData and ns.BossData.names
  local names = allNames and (allNames[encounterID] or allNames[canonical(encounterID)])
  if not names then
    local fallback = guideTable("bossNames")
    return fallback and fallback[canonical(encounterID)]
  end
  if type(names) == "table" then
    local name = names[nameColumn()]
    return (name and name ~= "") and name or names[1]
  end
  return names
end

-- NPC-ID eines Bosses für sein Porträt (ns.BossNpcs, nur Forever und Classic Era) oder nil ohne Daten
function InstanceBosses.NpcID(encounterID)
  local npcs = ns.BossNpcs
  return npcs and (npcs[encounterID] or npcs[canonical(encounterID)])
end

-- Level eines Bosses oder nil ohne Daten
function InstanceBosses.Level(encounterID)
  return ns.InstanceGuide and ns.InstanceGuide.bossLevels[encounterID]
end

-- Optionaler Rar-Boss (zählt nicht zum Fortschritt, nie Endboss)?
function InstanceBosses.IsRare(encounterID)
  local rares = ns.InstanceGuide and ns.InstanceGuide.rareBosses
  return rares ~= nil and rares[encounterID] == true
end

-- Echter Rare mit Spawn-Chance (Teil der Rar-Bosse, im Tracker erst nach dem Kill)?
function InstanceBosses.IsRareSpawn(encounterID)
  local spawns = guideTable("rareSpawns")
  return spawns ~= nil and spawns[encounterID] == true
end

-- Endboss einer Bossliste: ein Boss aus endBosses, sonst der letzte, der kein Rar-Boss ist (nil ohne Liste)
function InstanceBosses.EndBoss(list)
  if not list then return nil end
  local endBosses = guideTable("endBosses") or {}
  for _, encounterID in ipairs(list) do
    if endBosses[encounterID] then return encounterID end
  end
  for index = #list, 1, -1 do
    if not InstanceBosses.IsRare(list[index]) then return list[index] end
  end
  return nil
end

-- Flügel einer Karte ({ { encounterID, ... }, ... }, letzter = Endboss des Flügels) oder nil
local function wingsOf(mapID)
  local wings = guideTable("wings")
  return wings and mapID and wings[mapID]
end

-- Karte ohne festen Endboss (anyOrderMaps): der Pflichtboss der Liste, der als letzter fiel; nil, solange einer lebt
local function lastRequiredKill(record, list)
  if not list then return nil end
  local required = {}
  for _, id in ipairs(list) do
    if not InstanceBosses.IsRare(id) then required[id] = true end
  end
  local killed = InstanceBosses.Killed(record)
  for id in pairs(required) do
    if not killed[id] then return nil end
  end
  local last
  for id in string.gmatch(record.bosses or "", "%d+") do
    if required[tonumber(id)] then last = tonumber(id) end
  end
  return last
end

-- Schließt der Kill den Lauf ab? Mit Flügeln: Endboss irgendeines Flügels; Karte ohne festen Endboss: der letzte
-- Pflichtboss, der fiel; sonst Endboss der Bossliste
function InstanceBosses.IsEndBoss(record, encounterID)
  local wings = wingsOf(record.mapID)
  if not wings then
    if encounterID == nil then return false end
    local list = InstanceBosses.List(record.mapID, record.difficultyID)
    local anyOrder = guideTable("anyOrderMaps")
    if anyOrder and anyOrder[record.mapID] then return lastRequiredKill(record, list) == encounterID end
    return InstanceBosses.EndBoss(list) == encounterID
  end
  for _, wing in ipairs(wings) do
    if wing[#wing] == encounterID then return true end
  end
  return false
end

-- Endboss des Flügels, der für den Lauf zählt (ohne Flügel: der Endboss)? Ein zweiter Flügel in derselben Kopie ändert
-- weder Zeit noch Abschluss
function InstanceBosses.CompletesRun(record, encounterID)
  if not InstanceBosses.IsEndBoss(record, encounterID) then return false end
  for _, id in ipairs(InstanceBosses.RunList(record) or {}) do
    if id == encounterID then return true end
  end
  return false
end

-- Besiegte Rare ohne Encounter eines Laufs oder Journal-Eintrags in Kill-Reihenfolge: { { npcID, seconds, name } };
-- seconds ab dem ersten Kampf (moveAt, Instances.lua) wie die Splits
function InstanceBosses.Rares(record)
  local rares = {}
  for entry in string.gmatch(record.rares or "", "[^" .. RARE_SEPARATOR .. "]+") do
    local npcID, seconds, name = entry:match("^(%d+):(%d+):?(.*)$")
    if npcID then
      npcID = tonumber(npcID)
      local fallback = InstanceBosses.RareNpcName(record.mapID, npcID)
      rares[#rares + 1] = { npcID = npcID, seconds = math.max(0, tonumber(seconds) - (record.moveAt or 0)),
        name = name ~= "" and name or fallback }
    end
  end
  return rares
end

-- Englischer Rückfall-Name eines Rares der Instanz oder nil, wenn die NPC-ID dort kein bekannter Rare ist
function InstanceBosses.RareNpcName(mapID, npcID)
  local byMap = guideTable("rareNpcs")
  local rares = byMap and mapID and byMap[mapID]
  return rares and rares[npcID]
end

-- rares-Text um offset Sekunden verschieben (Wiedereintritt, Instances.lua); nil bleibt nil
function InstanceBosses.ShiftRares(text, offset)
  if not text then return nil end
  local shifted = {}
  for entry in string.gmatch(text, "[^" .. RARE_SEPARATOR .. "]+") do
    local npcID, seconds, rest = entry:match("^(%d+):(%d+)(.*)$")
    if npcID then shifted[#shifted + 1] = npcID .. ":" .. math.max(0, math.floor(tonumber(seconds) + offset + 0.5)) .. rest end
  end
  return table.concat(shifted, RARE_SEPARATOR)
end

-- Zahl der besiegten Rar-Bosse und Rare eines Laufs oder Journal-Eintrags
function InstanceBosses.RaresKilled(record)
  local count = #InstanceBosses.Rares(record)
  for id in pairs(InstanceBosses.Killed(record)) do
    if InstanceBosses.IsRare(id) then count = count + 1 end
  end
  return count
end

-- Letzte Boss-Meldung (für die Fehlersuche): { source = "encounter"|"died", id, name, success, counted } oder nil
function InstanceBosses.LastEvent()
  return lastEvent
end

-- Besiegte Bosse eines Laufs oder Journal-Eintrags als Menge { [encounterID] = true } und ihre Zahl
function InstanceBosses.Killed(record)
  local killed, count = {}, 0
  for id in string.gmatch(record.bosses or "", "%d+") do
    killed[tonumber(id)] = true
    count = count + 1
  end
  return killed, count
end

-- Zahl der besiegten Bosse einer Liste ohne Rar-Bosse und die Zahl der nötigen
local function countKilled(list, killed)
  local done, required = 0, 0
  for _, id in ipairs(list) do
    if not InstanceBosses.IsRare(id) then
      required = required + 1
      if killed[id] then done = done + 1 end
    end
  end
  return done, required
end

-- Flügel eines Laufs: Index des Flügels, dessen Endboss fiel, sonst des Flügels mit den meisten Kills (Rar-Bosse
-- zählen hier mit, z.B. Postmeister Malown); nil ohne Flügel oder ohne Kill darin. Zwei Flügel in einer Kopie: der
-- zuerst beendete zählt, damit Flügel und Zeit zusammengehören (record.bosses steht in Kill-Reihenfolge)
local function wingIndex(record, killed)
  local wings = wingsOf(record.mapID) or {}
  for id in string.gmatch(record.bosses or "", "%d+") do
    for index, wing in ipairs(wings) do
      if wing[#wing] == tonumber(id) then return index end
    end
  end
  local bestIndex, bestDone = nil, 0
  for index, wing in ipairs(wings) do
    local done = 0
    for _, id in ipairs(wing) do
      if killed[id] then done = done + 1 end
    end
    if done > bestDone then bestIndex, bestDone = index, done end
  end
  return bestIndex
end

-- Flügel nur aus den Boss-Kills (ohne Hinweis); nil ohne Kill in einem Flügel
function InstanceBosses.BossWing(record)
  return wingIndex(record, (InstanceBosses.Killed(record)))
end

-- Flügel aus den Boss-Kills, sonst der Hinweis record.wing, falls die Karte diesen Flügel hat
local function runWing(record, killed)
  local wings = wingsOf(record.mapID)
  return wingIndex(record, killed) or (wings and wings[record.wing or 0] and record.wing) or nil
end

function InstanceBosses.Wing(record)
  return runWing(record, (InstanceBosses.Killed(record)))
end

-- Bosse des Laufs: mit bekanntem Flügel dessen Liste, sonst die ganze Bossliste; nil ohne Liste
function InstanceBosses.RunList(record)
  local list = InstanceBosses.List(record.mapID, record.difficultyID)
  local wing = list and InstanceBosses.Wing(record)
  return wing and wingsOf(record.mapID)[wing] or list
end

-- Besiegte und nötige Bosse der Bossliste (mit Flügeln: des Flügels des Laufs) ohne Rar-Bosse; nil ohne Liste
function InstanceBosses.Progress(record)
  local list = InstanceBosses.RunList(record)
  if not list then return nil end
  return countKilled(list, (InstanceBosses.Killed(record)))
end

-- "3/7" (mit Bossliste, ohne Rar-Bosse), "3" (ohne Liste) oder nil, wenn es weder Liste noch Kill gibt
function InstanceBosses.ProgressText(record)
  local done, required = InstanceBosses.Progress(record)
  if done then return done .. "/" .. required end
  local _, count = InstanceBosses.Killed(record)
  return count > 0 and tostring(count) or nil
end

-- Tooltip-Zeilen: je Boss Symbol (Totenkopf = besiegt, Kopf = lebt), Position im Dungeon, Name und Level, wo bekannt,
-- und die Zeit bis zum Kill aus splits ({ [encounterID] = Sekunden }, optional); nil ohne Liste
function InstanceBosses.TooltipLines(record, splits)
  local list = InstanceBosses.RunList(record)
  if not list then return nil end
  local killed = InstanceBosses.Killed(record)
  local lines = { record.name or "?" }
  for index, id in ipairs(list) do
    local icon = killed[id] and ICON_DEAD or ICON_ALIVE
    local line = string.format("|T%s:%d|t %d. %s", icon, ICON_SIZE, index, InstanceBosses.Name(id) or "?")
    local level = InstanceBosses.Level(id)
    if level then line = string.format("%s (%d)", line, level) end
    local split = killed[id] and splits and splits[id]
    if split then line = line .. "  " .. ns.Format.Duration(split) end
    local total = killed[id] and ns.BossKills.Count(id)
    if total and total > 0 then line = line .. string.format(L.BOSS_KILLS_SUFFIX, ns.Format.Number(total)) end
    lines[#lines + 1] = line
  end
  return lines
end

-- Module, die auf den abgeschlossenen Lauf reagieren (Endboss gefallen): listener(run, encounterID), z.B. der
-- Dungeon-Recap (Tracking/RunMeter.lua)
local completedListeners = {}

function InstanceBosses.OnCompleted(listener)
  ns.RememberSource(listener, "InstanceBosses.lua")
  table.insert(completedListeners, listener)
end

-- Boss im offenen, laufenden Lauf als besiegt eintragen (jeder nur einmal); Endboss meldet den Abschluss
local function recordKill(id, source)
  local run = ns.Instances.GetCurrentRun()
  if not run or not ns.Instances.IsRunning() then return false end
  -- Einheiten-Fallback: die tote Boss-Leiche bleibt nach dem Wiederbetreten sichtbar, das ist keine neue Kopie
  if source ~= "unit" and run.unconfirmed and InstanceBosses.Killed(run.unconfirmed)[id] then
    ns.InstanceCopy.ReportNewCopy()
    run = ns.Instances.GetCurrentRun()
  end
  -- ein Kill-Ereignis (nicht die Leiche) eines vor dem Zurücksetzen gefallenen Bosses: neue Kopie, Sperre aufheben
  if source ~= "unit" and InstanceBosses.Killed({ bosses = run.resetBosses })[id] then run.resetBosses = nil end
  if InstanceBosses.Killed(run)[id] then return false end
  -- vor einem Zurücksetzen gefallen: die Leiche ist noch zu sehen, das ist kein neuer Kill
  if source == "unit" and InstanceBosses.Killed({ bosses = run.resetBosses })[id] then return false end
  sources.counted[#sources.counted + 1] = id .. ":" .. source
  run.bosses = run.bosses and (run.bosses .. SEPARATOR .. id) or tostring(id)
  local split = tostring(math.floor(ns.Instances.GetRunSeconds(run)))
  run.splits = run.splits and (run.splits .. SEPARATOR .. split) or split
  ns.Instances.NoteGroupSize(run)
  ns.Debug("instances", "boss killed (%s): %s, bosses %s", source, id, run.bosses)
  if InstanceBosses.CompletesRun(run, id) then
    ns.InstanceCopy.MarkCompleted()
    ns.Debug("instances", "dungeon completed: %s, bosses %s", run.name, InstanceBosses.ProgressText(run))
    local text = string.format(L.INSTANCE_COMPLETED, run.name or "?",
      ns.Format.Duration(math.max(0, ns.Instances.GetRunSeconds(run) - (run.moveAt or 0))),
      InstanceBosses.ProgressText(run))
    if ns.db.instanceCompletedChat then
      ns.Print(ns.InstanceRuns.IsNewBest() and (text .. " " .. L.DUNGEON_RUN_NEW_BEST) or text)
    end
    for _, listener in ipairs(completedListeners) do ns.SafeCall(listener, run, id) end
  end
  return true
end

-- Rare ohne Encounter im laufenden Lauf eintragen (jeder nur einmal)
local function recordRare(run, npcID, name)
  for _, rare in ipairs(InstanceBosses.Rares(run)) do
    if rare.npcID == npcID then return false end
  end
  local entry = npcID .. ":" .. math.floor(ns.Instances.GetRunSeconds(run)) .. ":" .. (name:gsub(RARE_SEPARATOR, ""))
  run.rares = run.rares and (run.rares .. RARE_SEPARATOR .. entry) or entry
  ns.Debug("instances", "rare killed: %s (%s)", name, npcID)
  return true
end

-- Kill-ID auf die Bossliste des laufenden Laufs abbilden (Aliase)
local function normalizeForRun(encounterID)
  local run = ns.Instances.GetCurrentRun()
  return InstanceBosses.Normalize(run and InstanceBosses.List(run.mapID, run.difficultyID), encounterID)
end

ns.RegisterEvent("ENCOUNTER_START", function() sources.encounterStart = sources.encounterStart + 1 end)

-- BOSS_KILL(encounterID, encounterName) kommt nur bei einem Sieg (forever EncounterInfoDocumentation.lua), falls
-- ENCOUNTER_END ausbleibt (LT-321); die Zählung ist über recordKill dedupliziert
ns.RegisterEvent("BOSS_KILL", function(encounterID, encounterName)
  sources.bossKill = sources.bossKill + 1
  if ns.IsSecret(encounterID) or type(encounterID) ~= "number" then return end
  local counted = recordKill(normalizeForRun(encounterID), "bosskill")
  if counted then
    lastEvent = { source = "bosskill", id = encounterID, success = SUCCESS, counted = counted,
      name = not ns.IsSecret(encounterName) and encounterName or nil }
  end
end)

ns.RegisterEvent("ENCOUNTER_END", function(encounterID, encounterName, _, _, success)
  sources.encounterEnd = sources.encounterEnd + 1
  if ns.IsSecret(encounterID) or ns.IsSecret(success) then return end
  local counted = success == SUCCESS and type(encounterID) == "number"
    and recordKill(normalizeForRun(encounterID), "encounter")
  lastEvent = { source = "encounter", id = encounterID, success = success, counted = counted,
    name = not ns.IsSecret(encounterName) and encounterName or nil }
end)

---------------------------------------------------------------------------
-- Fallback über gestorbene Gegner: Kampflog UNIT_DIED (Classic Era; Bossname oder NPC-ID) bzw. ohne Kampflog-Abruf
-- (WoW Forever, Client.CombatLogEventInfo) das Event UNIT_DIED(unitGUID) (forever UnitDocumentation.lua; NPC-ID ->
-- ns.BossNpcs, Name über UnitTokenFromGUID, falls der Gegner noch als Einheit sichtbar ist)
---------------------------------------------------------------------------
local namesOf = setmetatable({}, { __mode = "k" })  -- Bossliste -> { [Name] = encounterID }
local npcsOf = setmetatable({}, { __mode = "k" })   -- Bossliste -> { [NPC-ID] = encounterID }

local function bossByName(list, name)
  local index = namesOf[list]
  if not index then
    index = {}
    for _, id in ipairs(list) do
      local bossName = InstanceBosses.Name(id)
      if bossName then index[bossName] = id end
    end
    namesOf[list] = index
  end
  return index[name]
end

local function bossByNpc(list, npcID)
  local index = npcsOf[list]
  if not index then
    index = {}
    for _, id in ipairs(list) do
      local bossNpc = InstanceBosses.NpcID(id)
      if bossNpc then index[bossNpc] = id end
    end
    npcsOf[list] = index
  end
  return index[npcID]
end

-- Feldreihenfolge wie in DeathCounter.lua: 2 = Event, 8 = Ziel-GUID, 9 = Ziel-Name
local getCombatLogEventInfo = ns.Client.CombatLogEventInfo
local isSecret = issecretvalue

-- NPC-ID aus einer Kreatur-GUID ("Creature-0-Server-Instanz-Zone-NPC-ID-Spawn"), sonst nil
local function npcIDOf(guid)
  if type(guid) ~= "string" or (isSecret and isSecret(guid)) then return nil end
  return tonumber((guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")))
end
InstanceBosses.NpcIDOf = npcIDOf

-- Gestorbener Gegner (name kann nil sein): Rare über die NPC-ID, Boss über die NPC-ID oder den Namen
local function onEnemyDied(guid, name)
  local run = ns.Instances.GetCurrentRun()
  if not run or not ns.Instances.IsRunning() then return end
  local npcID = npcIDOf(guid)
  if npcID and InstanceBosses.RareNpcName(run.mapID, npcID) then
    recordRare(run, npcID, name or "")
    return
  end
  local list = InstanceBosses.List(run.mapID, run.difficultyID)
  local id = list and ((npcID and bossByNpc(list, npcID)) or (name and bossByName(list, name)))
  if id then
    lastEvent = { source = "died", id = id, name = name or InstanceBosses.Name(id), counted = recordKill(id, "died") }
  end
end

-- Läuft für jedes Kampflog-Event: zuerst die billigen Abbrüche (kein Tod)
local function onCombatLogEvent()
  local ok, _, subevent, _, _, _, _, _, destGUID, destName = pcall(getCombatLogEventInfo)
  if not ok or subevent ~= "UNIT_DIED" or (isSecret and isSecret(destName)) or type(destName) ~= "string" then return end
  onEnemyDied(destGUID, destName)
end

-- Name einer noch sichtbaren Einheit zur GUID (Ziel, Namensplakette, boss1...) oder nil
local function nameOfGuid(guid)
  local token = UnitTokenFromGUID and UnitTokenFromGUID(guid)
  if type(token) ~= "string" or ns.IsSecret(token) then return nil end
  local name = UnitName(token)
  if type(name) ~= "string" or ns.IsSecret(name) then return nil end
  return name
end

if ns.BossData and getCombatLogEventInfo then
  local combatLogFrame = CreateFrame("Frame")
  if pcall(combatLogFrame.RegisterEvent, combatLogFrame, "COMBAT_LOG_EVENT_UNFILTERED") then
    ns.SetEventScript(combatLogFrame, "COMBAT_LOG_EVENT_UNFILTERED InstanceBosses", onCombatLogEvent)
  end
elseif ns.BossData then
  ns.RegisterEvent("UNIT_DIED", function(guid)
    if npcIDOf(guid) then onEnemyDied(guid, nameOfGuid(guid)) end
  end)
end

-- LT-321: UNIT_DIED liefert in Forever-Instanzen nur geheime GUIDs. Dann zählt ein Boss, dessen Einheit (boss1..5,
-- Ziel, Fokus, Mouseover, Namensplaketten) laut UnitIsDead tot ist und dessen lesbarer Name in der Bossliste steht.
local DEAD_CHECK_UNITS = { "boss1", "boss2", "boss3", "boss4", "boss5", "target", "focus", "mouseover" }

local function bossOfDeadUnit(list, unit)
  local exists, dead = UnitExists(unit), UnitIsDead(unit)
  if ns.IsSecret(exists) or ns.IsSecret(dead) or not exists or not dead then return nil end
  local name = UnitName(unit)
  if type(name) ~= "string" or ns.IsSecret(name) then return nil end
  return bossByName(list, name), name
end

local function checkDeadUnits()
  local run = ns.Instances.GetCurrentRun()
  if not run or not ns.Instances.IsRunning() then return end
  local list = InstanceBosses.List(run.mapID, run.difficultyID)
  if not list then return end
  local function check(unit)
    local id, name = bossOfDeadUnit(list, unit)
    -- nur ein neuer Kill überschreibt lastEvent (die tote Einheit bleibt sekundenlang sichtbar)
    local counted = id and recordKill(id, "unit")
    if counted then
      lastEvent = { source = "unit", id = id, name = name, counted = counted }
    end
  end
  for _, unit in ipairs(DEAD_CHECK_UNITS) do check(unit) end
  for unit in pairs(ns.NamePlates.Active()) do check(unit) end
end

if ns.BossData and not getCombatLogEventInfo then
  ns.Every(1, checkDeadUnits)
end
InstanceBosses.CheckDeadUnits = checkDeadUnits

-- Für den Debug-Check LT321.bossKills.sources: wer hat welchen Boss dieser Sitzung gezählt, kamen die Encounter-Events
function InstanceBosses.Sources()
  return sources
end

-- Für den Debug-Check LT267.combatlog.api: Quelle des Fallbacks über gestorbene Gegner
function InstanceBosses.DeathSource()
  if not ns.BossData then return "none" end
  return getCombatLogEventInfo and "combatlog" or "unit_died"
end
