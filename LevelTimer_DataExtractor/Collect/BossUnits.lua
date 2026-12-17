-- Bosskampf-Mitschnitt (LT-708), Einheiten im Kampf (nur im Kampfversuch, Takt 0,5 s statt UNIT_HEALTH aller Raidmitglieder):
--   - Zeile "health": Gesundheit der Bosseinheiten boss1-8 in Prozent (pct, eine Nachkommastelle), nur bei Änderung um
--     mindestens 1 Prozentpunkt (und beim ersten Lesen), dazu hp/max beim ersten Lesen; Phasenwechsel zeigen sich als Sprung
--     oder Stillstand. Ist die Gesundheit geheim (Forever im Kampf), zählt secrets.health und pctRaw
--     (UnitHealthPercent) wird versucht, sonst nichts;
--   - Zeile "spawn": jeder neue NPC (GUID noch nicht im Versuch gesehen) über Bossrahmen und Namensplaketten, mit npc
--     (NPC-ID), name, guid, hostile (ist die GUID geheim: ohne npc/guid, dafür level, class, guidSecret; Spielerplaketten
--     fallen über UnitIsPlayer weg); höchstens MAX_SPAWNS je Versuch (Adds, Wellen, Zauberwerke). Plaketten werden erst
--     PLATE_DELAY nach NAME_PLATE_UNIT_ADDED gelesen (direkt danach sind Stufe/Feindlichkeit noch leer: Stufe 0, hostile
--     false), dazu reaction;
--   - Zähler plateAdded/plateRemoved im Versuch (counts) und Zeile "health" mit plate = true für Elite-/Boss-Plaketten
--     (UnitClassification elite/rareelite/worldboss/rare oder Stufe -1), nur lesbare Werte, da Forever keine Bosseinheiten hat;
--   - Zeile "threat": Bedrohung des Spielers (UnitThreatSituation 0-3 gesamt und gegen das Ziel) bei jeder Änderung im
--     Versuch; im Forever-Raid lesbar, während Ziel/Zauber geheim sind (Rückstoß, Tankwechsel, Flugphase zeigen sich hier).
--   - Zeile "model": UNIT_MODEL_CHANGED von Boss, Ziel, Fokus oder Plakette mit Stufe -1 oder Elite (Gestaltwandel,
--     Phasenmodell; so erkennen die Fojji-Packs die Formen des Dornenrats), je Kürzel höchstens alle MODEL_DEBOUNCE.
local _, X = ...
local BossLog = X.BossLog
if not BossLog then return end

local MAX_BOSS_UNITS = 8
local MAX_SPAWNS = 150
local MIN_CHANGE = 1  -- Prozentpunkte
local PLATE_DELAY = 0.2  -- Sekunden bis die Plakette Stufe/Feindlichkeit liefert
local BIG_CLASS = { elite = true, rareelite = true, worldboss = true, rare = true }
local attempt, last, seen, spawns

local function reset()
  local current = BossLog.Fight() or BossLog.Ambient()
  if current ~= attempt then attempt, last, seen, spawns = current, {}, {}, 0 end
  return current
end

-- UnitExists der Plakette (false ist ein gültiger Wert, daher kein "and ... or")
local function plateExists(unit, plate)
  if plate then return BossLog.Read("plateExists", UnitExists(unit)) end
end

local function noteSpawn(unit, plate)
  local guid = BossLog.Read("spawnGuid", UnitGUID(unit))
  if not guid then
    -- GUID geheim (Forever, fremde NPCs im Kampf): Zeile mit Einheit, Stufe, Einstufung; Bossrahmen nur einmal je Versuch
    if BossLog.IsPlayerUnit(unit) or (unit:find("^boss%d+$") and seen[unit]) then return end
    seen[unit] = true
    if spawns >= MAX_SPAWNS then return end
    spawns = spawns + 1
    local info = BossLog.UnitInfo(unit)
    BossLog.Add("spawn", { unit = unit, name = X.Readable((UnitName(unit))), level = info.level, class = info.class,
      hostile = info.hostile, reaction = info.reaction, guidSecret = true,
      exists = plateExists(unit, plate) })
    return
  end
  if seen[guid] then return end
  local kind, npcID = X.ParseGuid(guid)
  if kind ~= "Creature" and kind ~= "Vehicle" then return end
  seen[guid] = true
  if spawns >= MAX_SPAWNS then return end
  spawns = spawns + 1
  BossLog.Add("spawn", { unit = unit, npc = npcID, name = X.Readable((UnitName(unit))), guid = guid,
    hostile = UnitCanAttack and BossLog.Read("spawnHostile", UnitCanAttack("player", unit)) or nil,
    exists = plateExists(unit, plate) })
end

-- Ob die Plakette noch steht, sagt die Plakettenmenge (NAME_PLATE_UNIT_REMOVED), nicht UnitExists: das war auf Forever
-- im Kampf unlesbar/falsch und ließ jede Zeile ausfallen. "exists" steht in der Zeile, damit der Befund sichtbar ist.
local function noteLater(unit)
  if not (BossLog.Fight() or BossLog.Ambient()) or not X.LT.NamePlates.Active()[unit] then return end
  reset()
  noteSpawn(unit, true)
end

X.On("NAME_PLATE_UNIT_ADDED", function(unit)
  unit = X.Readable(unit)
  if type(unit) == "string" and (BossLog.Fight() or BossLog.Ambient()) then
    reset()
    BossLog.Tally("plateAdded")
    last[unit] = nil
    if C_Timer and C_Timer.After then
      C_Timer.After(PLATE_DELAY, function() X.SafeCall(noteLater, unit) end)
    else
      noteSpawn(unit, true)
    end
  end
end)

X.On("NAME_PLATE_UNIT_REMOVED", function(unit)
  unit = X.Readable(unit)
  if type(unit) == "string" and (BossLog.Fight() or BossLog.Ambient()) then
    BossLog.Tally("plateRemoved")
    if last then last[unit] = nil end
  end
end)

local function percent(unit)
  local hp, max = BossLog.Read("health", UnitHealth(unit)), BossLog.Read("health", UnitHealthMax(unit))
  if type(hp) == "number" and type(max) == "number" and max > 0 then
    return math.floor(hp / max * 1000 + 0.5) / 10, hp, max
  end
  if UnitHealthPercent then
    local ok, raw = pcall(UnitHealthPercent, unit, false)
    raw = ok and BossLog.Read("healthPct", raw) or nil
    if type(raw) == "number" then return nil, nil, nil, raw end
  end
end

local function sampleHealth(unit, plate)
  local pct, hp, max, raw = percent(unit)
  local previous = last[unit]
  if pct then
    if previous and math.abs(pct - previous) < MIN_CHANGE then return end
    last[unit] = pct
    local first = previous == nil
    BossLog.Add("health", { unit = unit, plate = plate, pct = pct, hp = first and hp or nil, max = first and max or nil })
  elseif raw and (not previous or math.abs(raw - previous) >= MIN_CHANGE) then
    last[unit] = raw
    BossLog.Add("health", { unit = unit, plate = plate, pctRaw = raw })
  end
end

local function sampleBoss(unit)
  noteSpawn(unit)
  sampleHealth(unit)
end

-- Elite-/Boss-Plakette: ohne lesbare Einstufung keine Zeile (kein Zählen, sonst jeder Takt in secrets)
local function samplePlate(unit)
  BossLog.Tally("plateSampled")
  local class, level = UnitClassification(unit), UnitLevel(unit)
  if X.IsSecret(class) or X.IsSecret(level) then return end
  if level == -1 or BIG_CLASS[class] then
    BossLog.Tally("plateBig")
    sampleHealth(unit, true)
  end
end

X.LT.Every(0.5, function()
  if not BossLog.Fight() then return end
  reset()
  for i = 1, MAX_BOSS_UNITS do
    local unit = "boss" .. i
    if UnitExists(unit) then sampleBoss(unit) end
  end
  for unit in pairs(X.LT.NamePlates.Active()) do
    if not BossLog.IsPlayerUnit(unit) then samplePlate(unit) end
  end
end)

local lastThreat, threatFight
X.On("UNIT_THREAT_SITUATION_UPDATE", function(unit)
  local fight = BossLog.Fight()
  if unit ~= "player" or not fight then return end
  if fight ~= threatFight then threatFight, lastThreat = fight, nil end
  local situation = BossLog.Read("threat", UnitThreatSituation("player"))
  local onTarget = UnitExists("target") and BossLog.Read("threat", UnitThreatSituation("player", "target")) or nil
  local key = tostring(situation) .. "/" .. tostring(onTarget)
  if key == lastThreat then return end
  lastThreat = key
  BossLog.Add("threat", { situation = situation, onTarget = onTarget })
end)

local MODEL_DEBOUNCE = 0.5
local modelSeen, modelFight = {}, nil
X.On("UNIT_MODEL_CHANGED", function(unit)
  local fight = BossLog.Fight()
  if not fight or X.IsSecret(unit) or type(unit) ~= "string" then return end
  if not (unit == "target" or unit == "focus" or unit:find("^boss%d$") or unit:find("^nameplate%d+$")) then return end
  if fight ~= modelFight then modelFight, modelSeen = fight, {} end
  local now = GetTime()
  if modelSeen[unit] and now - modelSeen[unit] < MODEL_DEBOUNCE then return end
  if BossLog.IsPlayerUnit(unit) then return end
  local info = BossLog.UnitInfo(unit)
  if info.level ~= -1 and not BIG_CLASS[info.class] then return end
  modelSeen[unit] = now
  BossLog.Add("model", { unit = unit, level = info.level, class = info.class })
end)
