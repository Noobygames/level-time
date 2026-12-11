-- Bosskampf-Mitschnitt (LT-708), Zauber ohne Kampflog (WoW Forever hat keinen; mit Kampflog: BossCombatLog.lua):
-- UNIT_SPELLCAST_START/CHANNEL_START/SUCCEEDED/INTERRUPTED/STOP/FAILED von Bosseinheiten (boss1-8), Namensplaketten,
-- Ziel, Fokus und Mouseover, sofern die Einheit ein NPC ist (Spieler und Gruppe zählen nicht; bei geheimer GUID, auf
-- Forever bei jedem fremden NPC im Kampf, entscheidet UnitIsPlayer).
-- Zeile "cast": ev (start/channel/success/interrupted/stop/failed), unit, npc (NPC-ID), spell, name, dur (Zauberdauer in
-- Sekunden aus UnitCastingInfo/UnitChannelInfo), interruptible, castTime (gemessen: Start bis Erfolg/Stop/Unterbrechung
-- derselben Einheit), level/class/hostile (UnitLevel, UnitClassification, UnitCanAttack), guidSecret.
-- Geheimes (Zauber-ID, Dauer) wird im Versuch gezählt
-- (secrets.castSpell, castDuration, castGuid), nicht geschrieben. Derselbe Wurf über zwei Einheitenkürzel (Ziel +
-- Plakette) bleibt auf beiden Kürzeln stehen; die spätere Zeile trägt alias = Kürzel der ersten (sonst wäre die Plakette
-- verdeckt). Auf demselben Kürzel fällt dieselbe Ereignisart (castGUID, falls lesbar, sonst innerhalb DEDUPE_SECONDS) weg.
-- Fingerabdruck ohne Zauber-ID (Forever im Kampf): seq (laufende Nummer der Zauber je Kürzel und Versuch), gap (Sekunden
-- seit dem letzten Zauber gleichen Fingerabdrucks auf dem Kürzel: Stufe, Einstufung, interruptible, dur), mark
-- (GetRaidTargetIndex), main ("target"/"focus", wenn die Einheit dieses Ziel/dieser Fokus ist). ev = channel unterscheidet
-- Kanalisieren von Wirken. Zähler je Einheitenart: counts castEv.<target|focus|mouseover|nameplate|boss> vor jedem Filter.
-- Zeile "target": UNIT_TARGET einer verfolgten Einheit, solange sie wirkt: unit, exists, victim (Gruppenkürzel des Ziels
-- per UnitIsUnit, sonst nicht gesetzt; geheim = secrets.targetVictim).
local _, X = ...
local BossLog = X.BossLog
if not BossLog or X.GET_COMBAT_EVENT then return end  -- mit Kampflog: BossCombatLog.lua

local EVENTS = { UNIT_SPELLCAST_START = "start", UNIT_SPELLCAST_CHANNEL_START = "channel",
  UNIT_SPELLCAST_SUCCEEDED = "success", UNIT_SPELLCAST_INTERRUPTED = "interrupted", UNIT_SPELLCAST_STOP = "stop",
  UNIT_SPELLCAST_FAILED = "failed" }
local MAX_SEEN = 300
local seen, seenCount = {}, 0   -- Ereignisart:castGUID -> erstes Kürzel
local attemptRef, seqs, lastFp = nil, {}, {}  -- Fingerabdruck-Zähler, je Versuch neu

local function isTrackedToken(unit)
  return unit == "target" or unit == "focus" or unit == "mouseover" or unit:find("^nameplate%d+$") ~= nil
    or unit:find("^boss%d+$") ~= nil
end

local function tokenClass(unit)
  return unit:match("^(%a+)%d*$") or unit
end

-- Zauberdauer in Sekunden aus dem laufenden Zauber oder der Kanalisierung; nil, wenn nicht lesbar
local function castTiming(unit, kind)
  local fn = kind == "channel" and UnitChannelInfo or UnitCastingInfo
  if not fn then return nil end
  local ok, _, _, _, startMs, endMs, _, _, a, b = pcall(fn, unit)
  if not ok then return nil end
  startMs, endMs = BossLog.Read("castDuration", startMs), BossLog.Read("castDuration", endMs)
  local interruptible
  local notInterruptible = kind == "channel" and a or b
  if type(notInterruptible) == "boolean" then interruptible = not notInterruptible end
  if type(startMs) ~= "number" or type(endMs) ~= "number" then return nil, interruptible end
  return math.floor((endMs - startMs) / 10 + 0.5) / 100, interruptible
end

-- "target"/"focus", wenn die Einheit (Plakette, Boss) dasselbe Wesen ist; nil, wenn nein oder geheim
local function mainTarget(unit)
  for _, token in ipairs({ "target", "focus" }) do
    if unit == token then return token end
    local ok, same = pcall(UnitIsUnit, unit, token)
    if ok and BossLog.Read("castMain", same) == true then return token end
  end
end

local DEDUPE_SECONDS = 1
local lastSeen = {}   -- Ereignisart:Kürzel -> Zeit, wenn weder castGUID noch GUID lesbar sind
local castStart = {}  -- Kürzel -> Beginn des laufenden Zaubers (GetTime)

local function onUnitCast(event, unit, castGUID, spellID)
  if not (BossLog.Fight() or BossLog.Ambient()) or X.IsSecret(unit) or type(unit) ~= "string" or not isTrackedToken(unit) then
    return
  end
  BossLog.Tally("castEv." .. tokenClass(unit))
  local guid = BossLog.Read("castGuid", UnitGUID(unit))
  if guid then
    local kind = X.ParseGuid(guid)
    if kind ~= "Creature" and kind ~= "Vehicle" then return end
  elseif BossLog.IsPlayerUnit(unit) then
    return
  end
  local _, npcID = X.ParseGuid(guid)
  local ev = EVENTS[event]
  local now = GetTime()
  local castTime
  if ev == "start" or ev == "channel" then
    castStart[unit] = now
  elseif castStart[unit] then
    castTime = math.floor((now - castStart[unit]) * 100 + 0.5) / 100
    castStart[unit] = nil
  end
  castGUID = X.Readable(castGUID)
  local alias
  if castGUID then
    local key = ev .. ":" .. tostring(castGUID)
    if seen[key] == unit then return end
    alias = seen[key]
    if not alias then
      if seenCount >= MAX_SEEN then seen, seenCount = {}, 0 end
      seen[key] = unit
      seenCount = seenCount + 1
    end
  elseif not guid then
    local key = ev .. ":" .. unit
    if lastSeen[key] and now - lastSeen[key] < DEDUPE_SECONDS then return end
    lastSeen[key] = now
  end
  local spell = BossLog.Read("castSpell", spellID)
  local dur, interruptible
  if ev == "start" or ev == "channel" then dur, interruptible = castTiming(unit, ev) end
  local name = spell and X.Call("C_Spell.GetSpellName", spell) or nil
  local info = BossLog.UnitInfo(unit)
  local seq, gap = nil, nil
  if attemptRef ~= (BossLog.Fight() or BossLog.Ambient()) then
    attemptRef, seqs, lastFp = BossLog.Fight() or BossLog.Ambient(), {}, {}
  end
  if ev == "start" or ev == "channel" then
    seqs[unit] = (seqs[unit] or 0) + 1
    seq = seqs[unit]
    local fp = table.concat({ unit, ev, tostring(info.level), tostring(info.class), tostring(interruptible), tostring(dur) }, "|")
    if lastFp[fp] then gap = math.floor((now - lastFp[fp]) * 100 + 0.5) / 100 end
    lastFp[fp] = now
  end
  local mark = GetRaidTargetIndex and BossLog.Read("castMark", GetRaidTargetIndex(unit)) or nil
  BossLog.Add("cast", { ev = ev, unit = unit, alias = alias, npc = npcID, spell = spell, name = name, dur = dur,
    castTime = castTime, interruptible = interruptible, level = info.level, class = info.class, hostile = info.hostile,
    reaction = info.reaction, seq = seq, gap = gap, mark = mark, main = mainTarget(unit), guidSecret = guid == nil or nil })
end

-- Namensplaketten: der Client schickt UNIT_SPELLCAST_* für nameplateN nur an Frames, die sich mit RegisterUnitEvent für genau
-- dieses Kürzel angemeldet haben (abgeleitet aus Blizzards CastingBarMixin:SetUnit je Plakette; ein einfaches
-- RegisterEvent lieferte im Raid nur "target"). Je Kürzel ein Frame, beim Login für alle Plätze (Plaketten existieren
-- nach /reload schon vor NAME_PLATE_UNIT_ADDED).
local MAX_PLATES = 40
local plateFrames = {}  -- Kürzel -> Frame

local function watchPlates()
  for index = 1, MAX_PLATES do
    local unit = "nameplate" .. index
    if not plateFrames[unit] then
      local frame = CreateFrame("Frame")
      frame:SetScript("OnEvent", function(_, event, ...) X.SafeCall(onUnitCast, event, ...) end)
      for event in pairs(EVENTS) do pcall(frame.RegisterUnitEvent, frame, event, unit) end
      plateFrames[unit] = frame
    end
  end
end
X.OnLogin(watchPlates)

for event in pairs(EVENTS) do
  X.On(event, function(unit, ...)
    if type(unit) == "string" and plateFrames[unit] then return end  -- kommt über den Plakettenframe
    onUnitCast(event, unit, ...)
  end)
end

---------------------------------------------------------------------------
-- Zielwechsel während eines Wirkens (Opfer, z.B. Zielzauber des Bosses)
---------------------------------------------------------------------------
-- Gruppenkürzel, auf das die Einheit "<unit>target" zeigt; nil bei Fremden, geheimem Vergleich oder ohne Gruppe
local function groupVictim(targetToken)
  local tokens = { "player" }
  local prefix = IsInRaid and IsInRaid() and "raid" or "party"
  local members = prefix == "raid" and (GetNumGroupMembers and GetNumGroupMembers() or 0) or 4
  for i = 1, members do tokens[#tokens + 1] = prefix .. i end
  for _, token in ipairs(tokens) do
    if UnitExists(token) then
      local ok, same = pcall(UnitIsUnit, targetToken, token)
      if ok then
        same = BossLog.Read("targetVictim", same)
        if same == nil then return nil end  -- geheim: einmal gezählt, nicht weiter vergleichen
        if same then return token end
      end
    end
  end
end

X.On("UNIT_TARGET", function(unit)
  if X.IsSecret(unit) or type(unit) ~= "string" or not castStart[unit] or not (BossLog.Fight() or BossLog.Ambient()) then
    return
  end
  local targetToken = unit .. "target"
  local exists = BossLog.Read("targetExists", UnitExists(targetToken))
  BossLog.Add("target", { unit = unit, exists = exists, victim = exists and groupVictim(targetToken) or nil })
end)
