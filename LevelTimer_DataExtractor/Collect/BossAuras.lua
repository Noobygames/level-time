-- Bosskampf-Mitschnitt (LT-708), Auren (UNIT_AURA, kein Kampflog nötig):
--   - Bosseinheiten (boss1-8): jede neue Aura (Buffs und Debuffs des Bosses) und Stapeländerungen (applications);
--   - Spieler und Gruppe (player, party1-4, raid1-40): neue schädliche Auren (Debuffs von Bossen, Mechaniken);
--     je Zauber höchstens eine Zeile pro Sekunde, "n" zählt die zusammengefassten Anwendungen (ein Raid-Debuff auf
--     20 Spielern ist eine Zeile mit n = 20), "units" = erstes betroffenes Kürzel.
-- Zeile "aura": unit, spell, name, stacks, duration (Sekunden), source (NPC-ID des Verursachers, falls lesbar), harmful.
-- Im Kampf sind Payload und Felder auf Forever geheim (SecretWhenAurasRestricted): dann zählt secrets.auraUpdate bzw.
-- auraField; für Gruppeneinheiten bleibt dann der Zeitpunkt als Zeile "auraTick" (unit = erstes Kürzel, n = Anzahl
-- geheimer Updates, je Sekunde zusammengefasst wie oben): Debuff-Wellen werden als Zeitreihe sichtbar.
-- Nachlese: AFTER_COMBAT_DELAY nach PLAYER_REGEN_ENABLED, sobald C_Secrets.ShouldAurasBeSecret() false ist, eine Zeile
-- "auraEnd" je schädlichem Zauber auf Spieler und Gruppe: spell, name, duration, left (Restzeit; Beginn = jetzt - duration
-- + left), stacks, dispel, n (Anzahl Einheiten). Sind Auren noch geheim: counts.auraAfterCombatSecret, keine Zeile.
local _, X = ...
local BossLog = X.BossLog
if not BossLog then return end

local MERGE_SECONDS = 1
local AFTER_COMBAT_DELAY = 0.5
local MAX_AURAS = 40
local stacksSeen = {}  -- "<Einheit>:<auraInstanceID>" -> Stapel (nur Bosse)
local lastLine = {}    -- Zauber-ID -> { time, pending }
local tickLast        -- { time, pending } der letzten Zeile auraTick
local attemptOfCache

local function resetOnNewAttempt()
  local attempt = BossLog.Fight() or BossLog.Ambient()
  if attempt ~= attemptOfCache then
    attemptOfCache = attempt
    stacksSeen, lastLine, tickLast = {}, {}, nil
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

-- Geheimes Update einer Gruppeneinheit: nur der Zeitpunkt, je Sekunde eine Zeile
local function addAuraTick(unit)
  local now = GetTime()
  if tickLast and now - tickLast.time < MERGE_SECONDS then
    tickLast.pending = tickLast.pending + 1
    return
  end
  BossLog.Add("auraTick", { unit = unit, n = 1 + (tickLast and tickLast.pending or 0) })
  tickLast = { time = now, pending = 0 }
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
  if BossLog.Read("auraUpdate", updateInfo) == nil or type(updateInfo) ~= "table" then
    if not boss and X.IsSecret(updateInfo) then addAuraTick(unit) end
    return
  end
  local added = BossLog.Read("auraUpdate", updateInfo.addedAuras)
  if not boss and X.IsSecret(updateInfo.addedAuras) then addAuraTick(unit) end
  for _, aura in ipairs(added or {}) do
    if type(aura) == "table" and not X.IsSecret(aura) then
      if boss then addBossAura(unit, aura) else addGroupAura(unit, aura) end
    else
      BossLog.Read("auraField", aura)
      if not boss then addAuraTick(unit) end
    end
  end
  local updated = BossLog.Read("auraUpdate", updateInfo.updatedAuraInstanceIDs)
  if boss and updated and C_UnitAuras and C_UnitAuras.GetAuraDataByAuraInstanceID then
    bossStackChanges(unit, updated)
  end
end)

-- Nachlese nach dem Kampf: Auren sind dann wieder lesbar (Restzeit und Dauer liefern den Beginn zurück)
local function groupUnits()
  local units = { "player" }
  local prefix = IsInRaid and IsInRaid() and "raid" or "party"
  local count = prefix == "raid" and (GetNumGroupMembers and GetNumGroupMembers() or 0) or 4
  for i = 1, count do units[#units + 1] = prefix .. i end
  return units
end

local function readAurasAfterCombat()
  if not (BossLog.Fight() or BossLog.Ambient()) then return end
  local secretFn = C_Secrets and C_Secrets.ShouldAurasBeSecret
  if secretFn and secretFn() ~= false then
    BossLog.Tally("auraAfterCombatSecret")
    return
  end
  local getAura = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
  if not getAura then return end
  local bySpell, order, now = {}, {}, GetTime()
  for _, unit in ipairs(groupUnits()) do
    for index = 1, MAX_AURAS do
      local ok, aura = pcall(getAura, unit, index, "HARMFUL")
      if not ok or type(aura) ~= "table" or X.IsSecret(aura) then break end
      local spell = X.Readable(aura.spellId)
      if spell then
        local entry = bySpell[spell]
        if not entry then
          local expires, duration = X.Readable(aura.expirationTime), X.Readable(aura.duration)
          entry = { spell = spell, name = X.Readable(aura.name), duration = duration, stacks = X.Readable(aura.applications),
            dispel = X.Readable(aura.dispelName), source = sourceNpc(aura.sourceUnit), n = 0,
            left = type(expires) == "number" and expires > 0 and math.floor((expires - now) * 10 + 0.5) / 10 or nil }
          bySpell[spell] = entry
          order[#order + 1] = entry
        end
        entry.n = entry.n + 1
      end
    end
  end
  for _, entry in ipairs(order) do BossLog.Add("auraEnd", entry) end
end

X.On("PLAYER_REGEN_ENABLED", function()
  if not (BossLog.Fight() or BossLog.Ambient()) or not (C_Timer and C_Timer.After) then return end
  C_Timer.After(AFTER_COMBAT_DELAY, function() X.SafeCall(readAurasAfterCombat) end)
end)
