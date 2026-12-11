-- Bosskampf-Mitschnitt (LT-708), Auren (UNIT_AURA, kein Kampflog nötig):
--   - Bosseinheiten (boss1-8): jede neue Aura (Buffs und Debuffs des Bosses) und Stapeländerungen (applications);
--   - Spieler und Gruppe (player, party1-4, raid1-40): neue schädliche Auren (Debuffs von Bossen, Mechaniken);
--     je Zauber höchstens eine Zeile pro Sekunde, "n" zählt die zusammengefassten Anwendungen (ein Raid-Debuff auf
--     20 Spielern ist eine Zeile mit n = 20), "units" = erstes betroffenes Kürzel.
-- Zeile "aura": unit, spell, name, stacks, duration (Sekunden), source (NPC-ID des Verursachers, falls lesbar), harmful.
-- Im Kampf sind Payload und Felder auf Forever geheim (SecretWhenAurasRestricted): dann zählt secrets.auraUpdate bzw.
-- auraField, und es gibt keine Zeile.
local _, X = ...
local BossLog = X.BossLog
if not BossLog then return end

local MERGE_SECONDS = 1
local stacksSeen = {}  -- "<Einheit>:<auraInstanceID>" -> Stapel (nur Bosse)
local lastLine = {}    -- Zauber-ID -> { time, pending }
local attemptOfCache

local function resetOnNewAttempt()
  local attempt = BossLog.Fight() or BossLog.Ambient()
  if attempt ~= attemptOfCache then
    attemptOfCache = attempt
    stacksSeen, lastLine = {}, {}
  end
  return attempt
end

local function sourceNpc(sourceUnit)
  sourceUnit = X.Readable(sourceUnit)
  if type(sourceUnit) ~= "string" then return nil end
  local ok, guid = pcall(UnitGUID, sourceUnit)
  if not ok then return nil end
  local _, npcID = X.ParseGuid(guid)
  return npcID
end

local function isGroupUnit(unit)
  return unit == "player" or unit:find("^party%d$") ~= nil or unit:find("^raid%d+$") ~= nil
end

local function auraFields(unit, aura)
  local spell = BossLog.Read("auraField", aura.spellId)
  return { unit = unit, spell = spell, name = BossLog.Read("auraField", aura.name),
    stacks = BossLog.Read("auraField", aura.applications), duration = BossLog.Read("auraField", aura.duration),
    harmful = BossLog.Read("auraField", aura.isHarmful), source = sourceNpc(aura.sourceUnit), n = 1 }
end

-- Gruppeneinheit: je Zauber und Sekunde nur eine Zeile
local function addGroupAura(unit, aura)
  local fields = auraFields(unit, aura)
  if fields.harmful ~= true or not fields.spell then return end
  local now = GetTime()
  local last = lastLine[fields.spell]
  if last and now - last.time < MERGE_SECONDS then
    last.pending = last.pending + 1
    return
  end
  fields.n = 1 + (last and last.pending or 0)
  lastLine[fields.spell] = { time = now, pending = 0 }
  BossLog.Add("aura", fields)
end

local function addBossAura(unit, aura)
  local fields = auraFields(unit, aura)
  local id = X.Readable(aura.auraInstanceID)
  if id then stacksSeen[unit .. ":" .. id] = fields.stacks or 0 end
  BossLog.Add("aura", fields)
end

local function bossStackChanges(unit, ids)
  for _, id in ipairs(ids) do
    id = X.Readable(id)
    local key = id and unit .. ":" .. id
    if key and stacksSeen[key] ~= nil then
      local ok, aura = pcall(C_UnitAuras.GetAuraDataByAuraInstanceID, unit, id)
      if ok and type(aura) == "table" and not X.IsSecret(aura) then
        local fields = auraFields(unit, aura)
        if fields.stacks and fields.stacks ~= stacksSeen[key] then
          stacksSeen[key] = fields.stacks
          fields.change = true
          BossLog.Add("aura", fields)
        end
      end
    end
  end
end

X.On("UNIT_AURA", function(unit, updateInfo)
  if not (BossLog.Fight() or BossLog.Ambient()) or X.IsSecret(unit) or type(unit) ~= "string" then return end
  local boss = unit:find("^boss%d$") ~= nil
  if not boss and (X.GET_COMBAT_EVENT or not isGroupUnit(unit)) then return end  -- Gruppe mit Kampflog: BossCombatLog.lua
  resetOnNewAttempt()
  if BossLog.Read("auraUpdate", updateInfo) == nil then return end
  if type(updateInfo) ~= "table" then return end
  for _, aura in ipairs(BossLog.Read("auraUpdate", updateInfo.addedAuras) or {}) do
    if type(aura) == "table" and not X.IsSecret(aura) then
      if boss then addBossAura(unit, aura) else addGroupAura(unit, aura) end
    else
      BossLog.Read("auraField", aura)
    end
  end
  local updated = BossLog.Read("auraUpdate", updateInfo.updatedAuraInstanceIDs)
  if boss and updated and C_UnitAuras and C_UnitAuras.GetAuraDataByAuraInstanceID then
    bossStackChanges(unit, updated)
  end
end)
