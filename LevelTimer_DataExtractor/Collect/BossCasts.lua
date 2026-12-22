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
-- Erkennung wie die Fojji-Raidpacks (ohne Zauber-ID): bar (castBarID, nie geheim; gleich über Ziel und Plakette?),
-- replay (START ohne castGUID = schon laufender Zauber wird sichtbar, kein neuer Zauber: castStart/seq bleiben),
-- kicked (bei interrupted: interruptedBy vorhanden, auch geheim), power (UnitPowerType des Wirkers), ev kickable/unkickable
-- (UNIT_SPELLCAST_INTERRUPTIBLE/NOT_INTERRUPTIBLE, z.B. Schildphasen), aimed (Zauber hat ein Ziel: UnitSpellTargetName
-- vorhanden, geheim zählt als ja) und bossTarget (UnitExists("<unit>target")) beim Start; AIM_DELAY später eine Zeile
-- "aim" mit unit, bar, aimed, bossTarget (Ziel steht oft erst kurz nach dem Start; Onyxias Abheben = Boss ohne Ziel).
-- ev = poll: Boss (Stufe -1) im Ziel eines Gruppenmitglieds (raidNtarget/partyNtarget) wirkt mit neuer castBarID, ohne
-- dass ein Ereignis über Ziel/Fokus/Plakette kam (Boss weit weg oder Plaketten aus), Takt POLL_SECONDS im Kampf.
-- Zeile "target": UNIT_TARGET einer verfolgten Einheit, solange sie wirkt: unit, exists, victim (Gruppenkürzel des Ziels
-- per UnitIsUnit, sonst nicht gesetzt; geheim = secrets.targetVictim).
local _, X = ...
local BossLog = X.BossLog
if not BossLog or X.GET_COMBAT_EVENT then return end  -- mit Kampflog: BossCombatLog.lua

local EVENTS = { UNIT_SPELLCAST_START = "start", UNIT_SPELLCAST_CHANNEL_START = "channel",
  UNIT_SPELLCAST_SUCCEEDED = "success", UNIT_SPELLCAST_INTERRUPTED = "interrupted", UNIT_SPELLCAST_STOP = "stop",
  UNIT_SPELLCAST_FAILED = "failed", UNIT_SPELLCAST_INTERRUPTIBLE = "kickable",
  UNIT_SPELLCAST_NOT_INTERRUPTIBLE = "unkickable" }
local KICK_FLAG_EVENTS = { kickable = true, unkickable = true }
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

-- Rückgabepositionen laut Blizzard-Doku (Forever, Era, Retail gleich): Start/Ende ms 4/5; Wirken: notInterruptible 8,
-- castBarID 10; Kanal: notInterruptible 7, castBarID 11
local INFO_POS = { cast = { notInterruptible = 8, bar = 10 }, channel = { notInterruptible = 7, bar = 11 } }

-- Zauberdauer in Sekunden, interruptible und castBarID des laufenden Zaubers oder der Kanalisierung; nil, wenn nicht lesbar
local function castTiming(unit, kind)
  local fn = kind == "channel" and UnitChannelInfo or UnitCastingInfo
  if not fn then return nil end
  local info = { pcall(fn, unit) }
  if not info[1] then return nil end
  local pos = INFO_POS[kind == "channel" and "channel" or "cast"]
  local startMs, endMs = BossLog.Read("castDuration", info[5]), BossLog.Read("castDuration", info[6])
  local notInterruptible = BossLog.Read("castInterruptible", info[pos.notInterruptible + 1])
  local interruptible
  if type(notInterruptible) == "boolean" then interruptible = not notInterruptible end
  local bar = X.Readable(info[pos.bar + 1])
  if type(startMs) ~= "number" or type(endMs) ~= "number" then return nil, interruptible, bar end
  return math.floor((endMs - startMs) / 10 + 0.5) / 100, interruptible, bar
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
local AIM_DELAY = 0.45
local barsSeen, barsFight = {}, nil  -- castBarID -> true im Versuch (Ereignis oder Abfrage)

local function noteBar(bar)
  local fight = BossLog.Fight() or BossLog.Ambient()
  if fight ~= barsFight then barsFight, barsSeen = fight, {} end
  if bar then barsSeen[bar] = true end
end

-- Hat der laufende Zauber ein Ziel? true auch bei geheimem Namen; nil, wenn die Abfrage nicht geht
local function spellAimed(unit)
  if not UnitSpellTargetName then return nil end
  local ok, name = pcall(UnitSpellTargetName, unit)
  if not ok then return nil end
  return X.IsSecret(name) or name ~= nil
end

local function bossHasTarget(unit)
  return BossLog.Read("targetExists", UnitExists(unit .. "target"))
end

local castStart = {}  -- Kürzel bzw. "bar:<castBarID>" -> Beginn des laufenden Zaubers (GetTime)

-- Ziel oder Plakette gehört jetzt einer anderen Einheit: deren Beginn nicht weiterreichen
X.On("PLAYER_TARGET_CHANGED", function() castStart.target = nil end)
X.On("NAME_PLATE_UNIT_REMOVED", function(unit)
  if not X.IsSecret(unit) and type(unit) == "string" then castStart[unit] = nil end
end)

-- castBarID aus dem Ereignis: bei INTERRUPTED nach interruptedBy (5.), sonst das 4. Argument nach unit
local function eventBar(ev, a4, a5)
  return X.Readable(ev == "interrupted" and a5 or a4)
end

local function onUnitCast(event, unit, castGUID, spellID, a4, a5)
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
  local info = BossLog.UnitInfo(unit)
  if KICK_FLAG_EVENTS[ev] then
    BossLog.Add("cast", { ev = ev, unit = unit, npc = npcID, level = info.level, class = info.class })
    return
  end
  local now = GetTime()
  local starting = ev == "start" or ev == "channel"
  local replay = starting and not X.IsSecret(castGUID) and castGUID == nil or nil  -- echte Starts haben eine (ggf. geheime) castGUID
  local bar = eventBar(ev, a4, a5)
  local dur, interruptible
  if starting then
    local infoBar
    dur, interruptible, infoBar = castTiming(unit, ev)
    bar = bar or infoBar
  end
  noteBar(bar)
  local barKey = bar and "bar:" .. tostring(bar) or nil
  local castTime
  if starting then
    if not replay then
      castStart[unit] = now
      if barKey then castStart[barKey] = now end
    end
  else
    -- mit castBarID zählt nur die: unter dem Kürzel kann noch der Zauber eines früheren Ziels stehen
    local started
    if barKey then started = castStart[barKey] else started = castStart[unit] end
    if started then castTime = math.floor((now - started) * 100 + 0.5) / 100 end
    castStart[unit] = nil
    if barKey then castStart[barKey] = nil end
  end
  castGUID = X.Readable(castGUID)
  local alias
  local seenKey = castGUID and ev .. ":" .. tostring(castGUID) or (barKey and ev .. ":" .. barKey)
  if seenKey then
    local key = seenKey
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
  local name = spell and X.Call("C_Spell.GetSpellName", spell) or nil
  local seq, gap, power, aimed, bossTarget = nil, nil, nil, nil, nil
  if attemptRef ~= (BossLog.Fight() or BossLog.Ambient()) then
    attemptRef, seqs, lastFp = BossLog.Fight() or BossLog.Ambient(), {}, {}
  end
  if starting then
    if UnitPowerType then power = BossLog.Read("castPower", (UnitPowerType(unit))) end
    aimed, bossTarget = spellAimed(unit), bossHasTarget(unit)
    if C_Timer and C_Timer.After then
      C_Timer.After(AIM_DELAY, function()
        X.SafeCall(function()
          if not (BossLog.Fight() or BossLog.Ambient()) then return end
          BossLog.Add("aim", { unit = unit, bar = bar, aimed = spellAimed(unit), bossTarget = bossHasTarget(unit) })
        end)
      end)
    end
  end
  if starting and not replay then
    seqs[unit] = (seqs[unit] or 0) + 1
    seq = seqs[unit]
    local fp = table.concat({ unit, ev, tostring(info.level), tostring(info.class), tostring(interruptible), tostring(dur) }, "|")
    if lastFp[fp] then gap = math.floor((now - lastFp[fp]) * 100 + 0.5) / 100 end
    lastFp[fp] = now
  end
  local mark = GetRaidTargetIndex and BossLog.Read("castMark", GetRaidTargetIndex(unit)) or nil
  BossLog.Add("cast", { ev = ev, unit = unit, alias = alias, npc = npcID, spell = spell, name = name, dur = dur,
    castTime = castTime, interruptible = interruptible, level = info.level, class = info.class, hostile = info.hostile,
    reaction = info.reaction, seq = seq, gap = gap, mark = mark, main = mainTarget(unit), guidSecret = guid == nil or nil,
    bar = bar, replay = replay, power = power, aimed = aimed, bossTarget = bossTarget,
    kicked = ev == "interrupted" and (X.IsSecret(a4) or a4 ~= nil) or nil })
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
-- Abfrage der Gruppenziele: Boss-Zauber ohne Ereignis (Boss nicht im eigenen Ziel, keine Plakette)
---------------------------------------------------------------------------
local POLL_SECONDS = 0.2
local MAX_RAID = 40

local function pollToken(token)
  if not UnitExists(token) then return end
  local level = X.Readable(UnitLevel(token))  -- ohne Geheim-Zähler: Abfrage läuft alle 0,2 s
  if level ~= -1 then return end
  for _, kind in ipairs({ "start", "channel" }) do
    local dur, interruptible, bar = castTiming(token, kind)
    if bar and not barsSeen[bar] then
      barsSeen[bar] = true
      local info = BossLog.UnitInfo(token)
      BossLog.Add("cast", { ev = "poll", unit = token, bar = bar, channel = kind == "channel" or nil, dur = dur,
        interruptible = interruptible, level = info.level, class = info.class, aimed = spellAimed(token),
        power = UnitPowerType and BossLog.Read("castPower", (UnitPowerType(token))) or nil })
      return
    end
  end
end

X.LT.Every(POLL_SECONDS, function()
  if not BossLog.Fight() then return end
  noteBar(nil)
  local prefix = IsInRaid and IsInRaid() and "raid" or "party"
  local count = prefix == "raid" and math.min(GetNumGroupMembers and GetNumGroupMembers() or 0, MAX_RAID) or 4
  pollToken("target")
  for i = 1, count do pollToken(prefix .. i .. "target") end
end)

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
