-- Gegner-Zauber und Todesursachen aus C_DamageMeter (LT-286, WoW Forever ohne Kampflog; Prüfung LT285.damageMeter.api).
-- Nach Kampfende (im Kampf sind die Werte geheim) wird die neueste Sitzung gelesen:
--   instances[Karten-ID].damageTaken[npcID][Schlüssel] = { names, count, deadly, avoidable }  (DamageTaken-Zauber je Quelle)
--   instances[Karten-ID].deaths = Anzahl Tode des Spielers (Deaths-Typ, isLocalPlayer)
-- Schlüssel ist die Zauber-ID, der Name kommt aus C_Spell.GetSpellName (creatureName ist die Begleiter-Kreatur).
-- Jede Sitzung wird nur einmal und erst gezählt, wenn nichts darin mehr geheim ist (sonst beim nächsten Kampfende).
-- Läuft nur, wenn IsDamageMeterAvailable() wahr ist und die Sitzungs-Funktionen existieren.
local _, X = ...

local DamageMeter = {}
X.DamageMeter = DamageMeter

local MAX_SOURCES = 40  -- Quellen je Sitzung
local READ_DELAY = 0.5  -- Sekunden nach Kampfende, bis die Werte lesbar sind (wie BossAuras)
local lastSession       -- zuletzt vorgemerkte Sitzungs-ID
local pending = {}      -- Sitzungs-ID -> Karten-ID, noch nicht lesbar gewesen
local status = { reads = 0, spells = 0, deaths = 0, secret = 0 }

local function available()
  local ok, isAvailable = pcall(C_DamageMeter.IsDamageMeterAvailable)
  return ok and isAvailable == true
end

-- Funktionsaufruf; nil bei Fehler, geheimem Ergebnis oder Nicht-Tabelle
local function fetch(fn, ...)
  local ok, value = pcall(fn, ...)
  if ok and X.IsSecret(value) then status.secret = status.secret + 1 end
  if not ok or type(value) ~= "table" or X.IsSecret(value) then return nil end
  return value
end

-- Liste aus einem Feld der Sitzung; leer bei geheimem oder fehlendem Feld
local function list(session, field)
  local value = session and session[field]
  if X.IsSecret(value) then status.secret = status.secret + 1 end
  if type(value) ~= "table" or X.IsSecret(value) then return {} end
  return value
end

local function recordSpell(instance, npcID, spell)
  local key = X.Readable(spell.spellID)
  if type(key) ~= "number" or key <= 0 then return end
  instance.damageTaken = instance.damageTaken or {}
  instance.damageTaken[npcID] = instance.damageTaken[npcID] or {}
  local entry = instance.damageTaken[npcID][key]
  if not entry then
    entry = { count = 0 }
    instance.damageTaken[npcID][key] = entry
  end
  X.SetName(entry, X.Call("C_Spell.GetSpellName", key))
  X.Increment(entry, "count")
  if X.Readable(spell.isDeadly) == true then X.Increment(entry, "deadly") end
  if X.Readable(spell.isAvoidable) == true then X.Increment(entry, "avoidable") end
  status.spells = status.spells + 1
end

-- Erst alles lesen, dann zählen: false, wenn etwas geheim war (dann beim nächsten Kampfende erneut)
local function readSession(sessionID, mapID)
  local types = Enum and Enum.DamageMeterType
  if not types then return false end
  local secretBefore = status.secret
  local spells = {}  -- { { npcID, spell }, ... }
  local sources = list(fetch(C_DamageMeter.GetCombatSessionFromID, sessionID, types.DamageTaken), "combatSources")
  if C_DamageMeter.GetCombatSessionSourceFromID then
    for index = 1, math.min(#sources, MAX_SOURCES) do
      local guid, creatureID = X.Readable(sources[index].sourceGUID), X.Readable(sources[index].sourceCreatureID)
      local _, guidNpc = X.ParseGuid(guid)
      local npcID = type(creatureID) == "number" and creatureID or guidNpc
      if npcID then
        local detail = fetch(C_DamageMeter.GetCombatSessionSourceFromID, sessionID, types.DamageTaken, guid, creatureID)
        for _, spell in ipairs(list(detail, "combatSpells")) do spells[#spells + 1] = { npcID, spell } end
      end
    end
  end
  local deaths = list(fetch(C_DamageMeter.GetCombatSessionFromID, sessionID, types.Deaths), "combatSources")
  if status.secret > secretBefore then return false end
  local instance = X.Record("instances", mapID)
  for _, entry in ipairs(spells) do recordSpell(instance, entry[1], entry[2]) end
  for _, source in ipairs(deaths) do
    if X.Readable(source.isLocalPlayer) == true then
      X.Increment(instance, "deaths")
      status.deaths = status.deaths + 1
    end
  end
  return true
end

-- Neueste Sitzung vormerken und alle noch offenen lesen: jeder Kampf hat eine eigene Sitzung
local function readSessions(mapID)
  local sessions = fetch(C_DamageMeter.GetAvailableCombatSessions)
  local last = sessions and sessions[#sessions]
  local newest = last and X.Readable(last.sessionID)
  if newest and newest ~= lastSession then lastSession, pending[newest] = newest, mapID end
  for sessionID, sessionMap in pairs(pending) do
    if readSession(sessionID, sessionMap) then
      pending[sessionID] = nil
      status.reads = status.reads + 1
    end
  end
end

local function onCombatEnd()
  local mapID = X.InstanceMap()
  if not mapID or not X.db or type(C_DamageMeter) ~= "table" or not C_DamageMeter.GetAvailableCombatSessions
    or not C_DamageMeter.GetCombatSessionFromID or not available() then return end
  C_Timer.After(READ_DELAY, function() X.SafeCall(readSessions, mapID) end)
end

X.On("PLAYER_REGEN_ENABLED", onCombatEnd)

-- Für die Prüfung: Zähler dieser Sitzung
function DamageMeter.Status()
  return { api = type(C_DamageMeter) == "table", reads = status.reads, spells = status.spells, deaths = status.deaths,
    secret = status.secret }
end
