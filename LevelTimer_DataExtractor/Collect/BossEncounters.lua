-- Bosskampf-Mitschnitt (LT-708), Ablauf: wann ein Versuch beginnt und endet (Speicher: BossLog.lua).
--   - Betreten einer Instanz: Rahmenversuch instance (Dungeon, Schlachtzug) bzw. bg (Schlachtfeld) mit Schwierigkeit,
--     Gruppengröße, Karten-ID; Verlassen oder Zonenwechsel beendet ihn;
--   - ENCOUNTER_START/END: Kampfversuch encounter mit Boss-ID, Name, Schwierigkeit, Gruppengröße, Erfolg (success 1 = Kill,
--     0 = Wipe) und den Bosseinheiten (boss1-8: NPC-ID, Name, GUID);
--   - Kampf in einer Instanz ohne Bossereignis (PLAYER_REGEN_DISABLED): Kampfversuch pull bis Kampfende;
--   - INSTANCE_ENCOUNTER_ENGAGE_UNIT (Bosseinheiten ändern sich, z.B. Adds oder Phasen), UNIT_TARGETABLE_CHANGED (Boss
--     taucht ab/auf), BOSS_KILL, INSTANCE_ENCOUNTER_OBJECTIVE_START/COMPLETE/UPDATE und Kampfende im Bosskampf (Wipe-Reset).
-- Alle Zeiten der Zeilen sind relativ zum Versuchsbeginn (also zu ENCOUNTER_START, beim Pull zum Kampfbeginn).
local _, X = ...
local BossLog = X.BossLog
if not BossLog then return end

local MAX_BOSS_UNITS = 8
local currentMap  -- Karten-ID des laufenden Rahmenversuchs

local function instanceFields()
  local name, kind, difficulty, difficultyName, maxPlayers, _, _, mapID, _, lfgID = GetInstanceInfo()
  local readable = X.Readable
  return { name = readable(name), type = readable(kind), difficulty = readable(difficulty),
    difficultyName = readable(difficultyName), maxPlayers = readable(maxPlayers), map = readable(mapID),
    lfgDungeonID = readable(lfgID) }
end

-- Bosseinheiten boss1..boss8: NPC-ID, Name, GUID (Geheimes wird gezählt)
function BossLog.BossUnits()
  local units = {}
  for i = 1, MAX_BOSS_UNITS do
    local unit = "boss" .. i
    if UnitExists(unit) then
      local guid = BossLog.Read("bossGuid", UnitGUID(unit))
      local _, npcID = X.ParseGuid(guid)
      units[#units + 1] = { unit = unit, npc = npcID, name = BossLog.Read("bossName", (UnitName(unit))), guid = guid }
    end
  end
  return units
end

local function groupSize()
  return GetNumGroupMembers and GetNumGroupMembers() or 1
end

---------------------------------------------------------------------------
-- Instanz (Rahmenversuch)
---------------------------------------------------------------------------
local function onWorld()
  local map = X.InstanceMap()
  if map == currentMap and (map ~= nil) == (BossLog.Ambient() ~= nil) then return end
  if BossLog.Fight() then BossLog.End("fight", { reason = "zone" }) end
  BossLog.End("ambient", { reason = "zone" })
  currentMap = map
  if not map then return end
  local fields = instanceFields()
  fields.group = groupSize()
  BossLog.Begin(fields.type == "pvp" and "bg" or "instance", fields)
end
X.On("PLAYER_ENTERING_WORLD", onWorld)
X.On("ZONE_CHANGED_NEW_AREA", onWorld)
X.OnLogin(function() currentMap = nil end)

---------------------------------------------------------------------------
-- Bosskampf
---------------------------------------------------------------------------
X.On("ENCOUNTER_START", function(encounterID, name, difficultyID, size)
  BossLog.Begin("encounter", { enc = X.Readable(encounterID), name = X.Readable(name), difficulty = X.Readable(difficultyID),
    size = X.Readable(size), group = groupSize(), map = X.InstanceMap(), units = BossLog.BossUnits() })
end)

X.On("ENCOUNTER_END", function(encounterID, name, difficultyID, size, success, unitStatus)
  local fight = BossLog.Fight()
  if not fight or fight.kind ~= "encounter" then
    -- ohne ENCOUNTER_START (Neuladen mitten im Kampf): nur festhalten
    BossLog.Add("encounter_end", { enc = X.Readable(encounterID), success = X.Readable(success), orphan = true })
    return
  end
  BossLog.End("fight", { enc = X.Readable(encounterID), name = X.Readable(name), difficulty = X.Readable(difficultyID),
    size = X.Readable(size), success = X.Readable(success), unitStatus = X.Readable(unitStatus),
    units = BossLog.BossUnits() })
end)

X.On("BOSS_KILL", function(encounterID, name)
  BossLog.Add("boss_kill", { enc = X.Readable(encounterID), name = X.Readable(name) })
end)

X.On("INSTANCE_ENCOUNTER_ENGAGE_UNIT", function()
  BossLog.Add("engage", { units = BossLog.BossUnits() })
end)

X.On("UNIT_TARGETABLE_CHANGED", function(unit)
  unit = X.Readable(unit)
  if type(unit) ~= "string" then return end
  local guid = BossLog.Read("targetableGuid", UnitGUID(unit))
  local _, npcID = X.ParseGuid(guid)
  BossLog.Add("targetable", { unit = unit, npc = npcID, name = X.Readable((UnitName(unit))),
    canAttack = BossLog.Read("targetable", UnitCanAttack and UnitCanAttack("player", unit)) })
end)

for _, event in ipairs({ "INSTANCE_ENCOUNTER_OBJECTIVE_START", "INSTANCE_ENCOUNTER_OBJECTIVE_COMPLETE",
  "INSTANCE_ENCOUNTER_OBJECTIVE_UPDATE", "SCENARIO_CRITERIA_UPDATE", "SCENARIO_UPDATE" }) do
  X.On(event, function(...)
    local first = ...
    BossLog.Add("objective", { event = event, id = X.Readable(first) })
  end)
end

---------------------------------------------------------------------------
-- Pull ohne Bossereignis
---------------------------------------------------------------------------
X.On("PLAYER_REGEN_DISABLED", function()
  local ambient = BossLog.Ambient()
  if ambient and ambient.kind == "instance" and not BossLog.Fight() then  -- im Schlachtfeld wäre jeder Kampf ein Pull
    BossLog.Begin("pull", { group = groupSize(), map = currentMap, units = BossLog.BossUnits() })
  end
end)

X.On("PLAYER_REGEN_ENABLED", function()
  local fight = BossLog.Fight()
  if not fight then return end
  if fight.kind == "pull" then
    BossLog.End("fight", { reason = "combatEnd" })
  else
    BossLog.Add("combat_end", {})  -- im Bosskampf: Kampf zurückgesetzt (Wipe) oder kurze Pause; ENCOUNTER_END folgt
  end
end)
