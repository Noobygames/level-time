-- NPCs (X.db.npcs[npcID]): Name, Level, Einstufung, Typ, Fraktion, Lebenspunkte und Kraft je Level, Orte, Kills und
-- Kill-XP. Quellen: Ziel, Mouseover und Interaktionsziel (mit Ort, weil nah), Namensplaketten (ohne Ort, weil bis
-- 40 Meter weit). Kill-XP aus der Chatzeile COMBATLOG_XPGAIN_FIRSTPERSON (Name -> zuletzt gesehener NPC dieses
-- Namens); gespeichert wird nur Grund-XP ohne Erholungs- oder Gruppenbonus, je "Spielerlevel:Gegnerlevel".
-- Felder: names, levels[level], classification, creatureType, family, faction, reaction, health[level],
-- power[level], powerType, spots/maps (X.AddSpot), seen, kills, xp["spieler:gegner"], instances[mapID], boss (war auf
-- einem Bossrahmen, INSTANCE_ENCOUNTER_ENGAGE_UNIT).
local _, X = ...

local Units = {}
X.Units = Units

local OBSERVE_SECONDS = 10  -- dieselbe Einheit (GUID) höchstens so oft auswerten
local PARTY_KILL_DEDUPE_SECONDS = 5  -- so lange zählt die XP-Zeile nach einem PARTY_KILL desselben NPCs nicht doppelt
local RECENT_SECONDS = 120  -- so lange gilt ein gesehener Name für Kill-XP
local DEFAULT_BOSS_FRAMES = 5  -- Bossrahmen, wenn der Client MAX_BOSS_FRAMES nicht setzt
local SPOT_UNITS = { target = true, mouseover = true, softinteract = true, softenemy = true }

local observedAt = {}       -- GUID -> GetTime(); geleert bei jedem Ladebildschirm
local recentByName = {}     -- Name -> { id, level, time }
Units.lastKill = nil        -- { id, time } für Quests und Beute
local partyKillAt = {}      -- npcID -> GetTime() des letzten gezählten PARTY_KILL
-- Zähler seit dem letzten Ladebildschirm (je Instanz) für die Prüfung LT279.kills.events; deadSecretGuid = tote
-- Einheit per Token gefunden, aber ihre GUID ist geheim; plates = Namensplaketten beim letzten geheimen Kill
local function newKillStatus()
  return { partyKills = 0, npcKills = 0, unitDied = 0, secretGuids = 0, unnamed = 0, unitToken = 0,
    secretSkipped = 0, deadSecretGuid = 0, plates = 0 }
end
local killStatus = newKillStatus()
local countedGuids = {}     -- GUID -> true: dieser Kill ist schon gezählt (PARTY_KILL und Einheiten-Token doppelt)
local DEAD_CHECK_UNITS = { "target", "focus", "mouseover", "boss1", "boss2", "boss3", "boss4", "boss5" }

local function readUnit(fn, unit)
  if type(fn) ~= "function" then return nil end
  local ok, value = pcall(fn, unit)
  return ok and X.Readable(value) or nil
end

-- Einheit auswerten; Rückgabe npcID oder nil (Spieler, Begleiter, geheime GUID)
function Units.Observe(unit)
  if not X.db then return nil end
  local guid = readUnit(UnitGUID, unit)
  local kind, id = X.ParseGuid(guid)
  if kind ~= "Creature" or not id then return nil end
  local now = GetTime()
  if observedAt[guid] and now - observedAt[guid] < OBSERVE_SECONDS then return id end
  observedAt[guid] = now

  local record = X.Record("npcs", id)
  X.SetName(record, readUnit(UnitName, unit))
  local level = readUnit(UnitLevel, unit)
  if type(level) == "number" then
    record.levels = record.levels or {}
    X.Increment(record.levels, level)
    local health, power = readUnit(UnitHealthMax, unit), readUnit(UnitPowerMax, unit)
    if type(health) == "number" and health > 0 then
      record.health = record.health or {}
      record.health[level] = math.max(record.health[level] or 0, health)
    end
    if type(power) == "number" and power > 0 then
      record.power = record.power or {}
      record.power[level] = math.max(record.power[level] or 0, power)
      record.powerType = readUnit(UnitPowerType, unit)
    end
    recentByName[readUnit(UnitName, unit) or ""] = { id = id, level = level, time = now }
  end
  record.classification = readUnit(UnitClassification, unit) or record.classification
  record.creatureType = readUnit(UnitCreatureType, unit) or record.creatureType
  record.family = readUnit(UnitCreatureFamily, unit) or record.family
  record.faction = readUnit(UnitFactionGroup, unit) or record.faction
  local reaction = UnitReaction and X.Readable(UnitReaction(unit, "player"))
  if type(reaction) == "number" then record.reaction = reaction end
  X.Increment(record, "seen")
  if SPOT_UNITS[unit] then X.AddSpot(record) end
  local mapID = X.InstanceMap()
  if mapID then
    record.instances = record.instances or {}
    record.instances[mapID] = true
  end
  return id
end

for _, event in ipairs({ "PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT", "PLAYER_SOFT_INTERACT_CHANGED" }) do
  X.On(event, function()
    local unit = event == "PLAYER_TARGET_CHANGED" and "target" or event == "UPDATE_MOUSEOVER_UNIT" and "mouseover"
      or "softinteract"
    Units.Observe(unit)
  end)
end
X.On("NAME_PLATE_UNIT_ADDED", Units.Observe)

-- Bossrahmen (boss1..bossN) beim Kampfbeginn: diese NPCs sind Bosse (Event fehlt in Classic Era, dort ohne Flagge)
X.On("INSTANCE_ENCOUNTER_ENGAGE_UNIT", function()
  for index = 1, MAX_BOSS_FRAMES or DEFAULT_BOSS_FRAMES do
    local id = Units.Observe("boss" .. index)
    if id then X.Record("npcs", id).boss = true end
  end
end)
X.On("PLAYER_ENTERING_WORLD", function() observedAt = {}; countedGuids = {}; killStatus = newKillStatus() end)

---------------------------------------------------------------------------
-- Kill-XP
---------------------------------------------------------------------------
local xpFormat = COMBATLOG_XPGAIN_FIRSTPERSON
local xpPattern, xpOrder = X.PatternFromFormat(xpFormat)

-- npcID zu einem Namen, wenn er kürzlich gesehen wurde
function Units.RecentByName(name)
  local seen = name and recentByName[name]
  if seen and GetTime() - seen.time <= RECENT_SECONDS then return seen end
end

X.On("CHAT_MSG_COMBAT_XP_GAIN", function(text)
  local args = X.MatchFormat(text, xpPattern, xpOrder)
  if not args or not X.db then return end
  local name, xp = args[1], tonumber(args[2])
  local seen = Units.RecentByName(name)
  if not seen or not xp then return end
  local record = X.Record("npcs", seen.id)
  if GetTime() - (partyKillAt[seen.id] or -math.huge) > PARTY_KILL_DEDUPE_SECONDS then X.Increment(record, "kills") end
  Units.lastKill = { id = seen.id, time = GetTime() }
  -- nur die reine Grundzeile: mit Bonus (Erholung, Gruppe) wäre der Wert nicht vergleichbar
  if text == string.format(xpFormat, name, xp) then
    local playerLevel = X.Readable(UnitLevel("player"))
    record.xp = record.xp or {}
    record.xp[tostring(playerLevel) .. ":" .. tostring(seen.level)] = xp
  end
end)

-- Zuletzt besiegter Gegner, wenn höchstens maxAge Sekunden her
function Units.LastKill(maxAge)
  local kill = Units.lastKill
  if kill and GetTime() - kill.time <= maxAge then return kill.id end
end

-- Kills über PARTY_KILL (eigener oder Gruppen-Kill; Ersatz für den Kampflog in WoW Forever). Der Name steht im
-- Datensatz, wenn der NPC vorher als Ziel/Namensplakette gesehen wurde, sonst bleibt es bei der NPC-ID.
-- UNIT_DIED (auch fremde Weltkills) zählt nur für die Prüfung. Ist die GUID geheim, zählt der Einheiten-Token-Weg
-- (countDeadUnits). Gespeichert wird wie bei der XP-Zeile: npcs[npcID].kills (Ausfuhr: tools/extractor/instances.go).
local function countKill(id, guid, now)
  local record = X.Record("npcs", id)
  X.Increment(record, "kills")
  if not record.names then killStatus.unnamed = killStatus.unnamed + 1 end
  killStatus.npcKills = killStatus.npcKills + 1
  partyKillAt[id] = now
  Units.lastKill = { id = id, time = now }
  if guid then countedGuids[guid] = true end
end

-- Geheime PARTY_KILL-GUID (Instanzen, LT-321): tote Einheiten über Token suchen (lesbare UnitGUID, UnitIsDead) und je
-- GUID einmal zählen. Rückgabe: Anzahl neu gezählter Kills.
local function countDeadUnits(now)
  local tokens = { unpack(DEAD_CHECK_UNITS) }
  local plates = C_NamePlate and C_NamePlate.GetNamePlates and C_NamePlate.GetNamePlates() or {}
  for _, plate in ipairs(plates) do tokens[#tokens + 1] = plate.namePlateUnitToken end
  killStatus.plates = #plates
  local counted = 0
  for _, unit in ipairs(tokens) do
    local exists, dead = readUnit(UnitExists, unit), readUnit(UnitIsDead, unit)
    if exists and dead and X.IsSecret(UnitGUID(unit)) then killStatus.deadSecretGuid = killStatus.deadSecretGuid + 1 end
    local guid = exists and dead and readUnit(UnitGUID, unit)
    local kind, id = X.ParseGuid(guid)
    if kind == "Creature" and id and not countedGuids[guid] then
      countKill(id, guid, now)
      killStatus.unitToken = killStatus.unitToken + 1
      counted = counted + 1
    end
  end
  return counted
end

if not X.GET_COMBAT_EVENT then
  X.On("PARTY_KILL", function(_, targetGUID)
    killStatus.partyKills = killStatus.partyKills + 1
    if not X.db then return end
    local now = GetTime()
    if X.IsSecret(targetGUID) then
      killStatus.secretGuids = killStatus.secretGuids + 1
      if countDeadUnits(now) == 0 then killStatus.secretSkipped = killStatus.secretSkipped + 1 end
      return
    end
    local kind, id = X.ParseGuid(targetGUID)
    if kind ~= "Creature" or not id or countedGuids[targetGUID] then return end
    countKill(id, targetGUID, now)
  end)
  X.On("UNIT_DIED", function() killStatus.unitDied = killStatus.unitDied + 1 end)
end

-- Für die Prüfung: Zähler seit dem letzten Ladebildschirm (partyKills = Ereignisse, npcKills = davon gezählte NPCs)
function Units.KillStatus()
  return { partyKills = killStatus.partyKills, npcKills = killStatus.npcKills, unitDied = killStatus.unitDied,
    secretGuids = killStatus.secretGuids, unnamed = killStatus.unnamed, unitToken = killStatus.unitToken,
    secretSkipped = killStatus.secretSkipped, deadSecretGuid = killStatus.deadSecretGuid, plates = killStatus.plates,
    active = X.GET_COMBAT_EVENT == nil }
end
