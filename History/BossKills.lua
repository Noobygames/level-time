-- Boss-Kills über alle Instanz-Läufe (LT-771): wie oft ein Charakter einen Boss besiegt hat und seine schnellste Zeit.
-- Quelle: record.bosses/splits der Läufe aus History.GetInstanceLog (InstanceBosses.lua, InstanceRuns.Splits), also
-- auch Kills ohne Erfahrung (Stufe 60). Forever-Aliase zählen als ein Boss (InstanceBosses.Normalize ohne Liste =
-- Gruppen-ID). Je Charakter zwischengespeichert, bis sich das Journal oder der Kill-Text des offenen Laufs ändert.
local _, ns = ...
local InstanceBosses = ns.InstanceBosses

local BossKills = {}
ns.BossKills = BossKills

local cache = {}  -- [Charakter] = { records, current, counts = { [Gruppen-ID] = Anzahl }, fastest = { [Gruppen-ID] = Sekunden } }

local function build(records)
  local counts, fastest = {}, {}
  for _, record in ipairs(records) do
    -- Kills zählen aus dem Bossnamen-Text, auch ohne passende Splits (ältere Version); Zeiten nur mit Splits
    for id in string.gmatch(record.bosses or "", "%d+") do
      local group = InstanceBosses.Normalize(nil, tonumber(id))
      counts[group] = (counts[group] or 0) + 1
    end
    for id, seconds in pairs(ns.InstanceRuns.Splits(record)) do
      local group = InstanceBosses.Normalize(nil, id)
      if not fastest[group] or seconds < fastest[group] then fastest[group] = seconds end
    end
  end
  return counts, fastest
end

local function stats(characterKey)
  local records = ns.History.GetInstanceLog(characterKey)
  local first = records[1]
  local current = first and ((first.bosses or "") .. "|" .. (first.splits or "")) or ""
  local entry = cache[characterKey]
  if not entry or entry.records ~= records or entry.current ~= current then
    entry = { records = records, current = current }
    entry.counts, entry.fastest = build(records)
    cache[characterKey] = entry
  end
  return entry
end

-- Anzahl der Kills dieses Charakters (Standard: eingeloggter Charakter)
function BossKills.Count(encounterID, characterKey)
  return stats(characterKey or ns.characterKey).counts[InstanceBosses.Normalize(nil, encounterID)] or 0
end

-- Kills aller Charaktere zusammen
function BossKills.CountAll(encounterID)
  local total = 0
  for _, key in ipairs(ns.History.GetCharacterKeys()) do total = total + BossKills.Count(encounterID, key) end
  return total
end

-- Schnellster Kill in Sekunden ab dem ersten Kampf, nil ohne Kill mit Zeit
function BossKills.Fastest(encounterID, characterKey)
  return stats(characterKey or ns.characterKey).fastest[InstanceBosses.Normalize(nil, encounterID)]
end

-- Boss (Gruppen-ID) zu einer NPC-ID über ns.BossNpcs, einmal gebaut; nil für Gegner, die kein Boss sind
local bossOfNpc
function BossKills.EncounterOfNpc(npcID)
  if not bossOfNpc then
    bossOfNpc = {}
    for id, npc in pairs(ns.BossNpcs or {}) do bossOfNpc[npc] = InstanceBosses.Normalize(nil, id) end
  end
  return bossOfNpc[npcID]
end
