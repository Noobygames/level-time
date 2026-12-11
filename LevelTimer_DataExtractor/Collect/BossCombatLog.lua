-- Bosskampf-Mitschnitt (LT-708), Kampflog-Teil für Clients mit Kampflog (nur Era; Retail sperrt ihn, WoW Forever hat keinen:
-- dort BossCasts.lua, BossAuras.lua, BossDeaths.lua). Feldreihenfolge wie CombatSpells.lua: 2 Event, 4/5 Quell-GUID/-Name,
-- 8/9 Ziel-GUID/-Name, 12 Zauber-ID, 13 Zaubername, 15 Schaden (SWING_DAMAGE: 12).
-- Zeilen: "cast" (ev start/success/interrupted, npc, spell, name), "aura" (NPC-Aura auf Spieler: ev applied/dose/removed,
-- target, n = zusammengefasste Anwendungen je Zauber und Sekunde), "spawn" (SPELL_SUMMON), "npc_death" (npc) und "death"
-- (Spieler: lastHits = letzte LAST_HITS Treffer mit Quelle, Zauber, Schaden). Geheime GUIDs zählen als secrets.clog.
local _, X = ...
local BossLog = X.BossLog
local getEventInfo = X.GET_COMBAT_EVENT
if not BossLog or not getEventInfo then return end

local LAST_HITS = 5
local MAX_TRACKED_PLAYERS = 60
local MERGE_SECONDS = 1
local CASTS = { SPELL_CAST_START = "start", SPELL_CAST_SUCCESS = "success", SPELL_INTERRUPT = "interrupted" }
local AURAS = { SPELL_AURA_APPLIED = "applied", SPELL_AURA_APPLIED_DOSE = "dose", SPELL_AURA_REMOVED = "removed" }
local DAMAGE = { SPELL_DAMAGE = true, SPELL_PERIODIC_DAMAGE = true, RANGE_DAMAGE = true, SWING_DAMAGE = true }
local WANTED = { UNIT_DIED = true, SPELL_SUMMON = true }
for event in pairs(CASTS) do WANTED[event] = true end
for event in pairs(AURAS) do WANTED[event] = true end
for event in pairs(DAMAGE) do WANTED[event] = true end

local hits, hitPlayers = {}, 0  -- Ziel-GUID des Spielers -> Liste der letzten Treffer
local auraLast = {}              -- Zauber-ID -> { time, pending }

local function kindOf(guid)
  return X.ParseGuid(guid)
end

local function remember(destGUID, sourceName, spellID, spellName, amount)
  local list = hits[destGUID]
  if not list then
    if hitPlayers >= MAX_TRACKED_PLAYERS then hits, hitPlayers = {}, 0 end
    list = {}
    hits[destGUID], hitPlayers = list, hitPlayers + 1
  end
  list[#list + 1] = { source = sourceName, spell = spellID, name = spellName, amount = amount }
  if #list > LAST_HITS then table.remove(list, 1) end
end

local function onEvent()
  if not (BossLog.Fight() or BossLog.Ambient()) then return end
  local ok, _, subevent, _, sourceGUID, sourceName, _, _, destGUID, destName, _, _, spellID, spellName, _, amount =
    pcall(getEventInfo)
  if not ok or X.IsSecret(subevent) or not WANTED[subevent] then return end
  if X.IsSecret(sourceGUID) or X.IsSecret(destGUID) then
    BossLog.Read("clog", X.IsSecret(sourceGUID) and sourceGUID or destGUID)
    return
  end
  local sourceKind, sourceNpc = kindOf(sourceGUID)
  local destKind, destNpc = kindOf(destGUID)
  local fromNpc = sourceKind == "Creature" or sourceKind == "Vehicle"
  if DAMAGE[subevent] then
    if destKind == "Player" then
      local dealt = subevent == "SWING_DAMAGE" and spellID or amount
      remember(destGUID, X.Readable(sourceName), subevent ~= "SWING_DAMAGE" and X.Readable(spellID) or 0,
        subevent ~= "SWING_DAMAGE" and X.Readable(spellName) or "melee", X.Readable(dealt))
    end
  elseif subevent == "UNIT_DIED" then
    if destKind == "Player" then
      BossLog.Add("death", { name = X.Readable(destName), lastHits = hits[destGUID] })
      hits[destGUID] = nil
    elseif destNpc then
      BossLog.Add("npc_death", { npc = destNpc, name = X.Readable(destName) })
    end
  elseif subevent == "SPELL_SUMMON" then
    if fromNpc then BossLog.Add("spawn", { npc = destNpc, name = X.Readable(destName), guid = destGUID, by = sourceNpc }) end
  elseif CASTS[subevent] then
    local npc = subevent == "SPELL_INTERRUPT" and destNpc or sourceNpc
    if fromNpc or (subevent == "SPELL_INTERRUPT" and destNpc) then
      BossLog.Add("cast", { ev = CASTS[subevent], npc = npc, spell = X.Readable(spellID), name = X.Readable(spellName) })
    end
  elseif AURAS[subevent] and fromNpc and destKind == "Player" then
    local now = GetTime()
    local last = auraLast[spellID]
    if last and now - last.time < MERGE_SECONDS then
      last.pending = last.pending + 1
      return
    end
    auraLast[spellID] = { time = now, pending = 0 }
    BossLog.Add("aura", { ev = AURAS[subevent], npc = sourceNpc, spell = X.Readable(spellID),
      name = X.Readable(spellName), target = X.Readable(destName), n = 1 + (last and last.pending or 0) })
  end
end

X.On("COMBAT_LOG_EVENT_UNFILTERED", onEvent)
