-- Bosskampf-Mitschnitt (LT-708), Blizzards Bossleiste (C_EncounterTimeline, auf Forever
-- ungeprüft, Prüfung LT708.raid.timelineLive): Zeile "timeline" mit
-- ev (added/state/removed/highlight/blocked), id (Ereignis-ID, nie geheim), und bei "added" spell, name, duration (Sekunden bis
-- zur Fähigkeit), queue (maxQueueDuration), severity, source, approx; bei "state" der Zustand (C_EncounterTimeline.GetEventState).
-- Auf Retail die beste Vorlage für Bossfähigkeits-Timer; spell/name sind im Kampf teils geheim (secrets.timeline), die
-- Dauer und die Ereignis-ID nie. Auf Clients ohne Bossleiste (Era) meldet X.On die Events nicht, nichts passiert.
local _, X = ...
local BossLog = X.BossLog
if not BossLog then return end

X.On("ENCOUNTER_TIMELINE_EVENT_ADDED", function(info)
  if type(info) ~= "table" then return end
  BossLog.Add("timeline", { ev = "added", id = X.Readable(info.id), spell = BossLog.Read("timeline", info.spellID),
    name = BossLog.Read("timeline", info.spellName), duration = X.Readable(info.duration),
    queue = X.Readable(info.maxQueueDuration), severity = BossLog.Read("timeline", info.severity),
    source = X.Readable(info.source), approx = BossLog.Read("timeline", info.isApproximate) })
end)

local function eventState(id)
  local fn = C_EncounterTimeline and C_EncounterTimeline.GetEventState
  if not fn or X.IsSecret(id) then return nil end
  local ok, state = pcall(fn, id)
  return ok and BossLog.Read("timeline", state) or nil
end

-- Restzeit in Sekunden (Pausen zeigen sich als gleichbleibende Restzeit bei state)
local function timeLeft(id)
  local fn = C_EncounterTimeline and C_EncounterTimeline.GetEventTimeRemaining
  if not fn or X.IsSecret(id) then return nil end
  local ok, left = pcall(fn, id)
  left = ok and BossLog.Read("timeline", left) or nil
  return type(left) == "number" and math.floor(left * 10 + 0.5) / 10 or nil
end

local EVENTS = { ENCOUNTER_TIMELINE_EVENT_STATE_CHANGED = "state", ENCOUNTER_TIMELINE_EVENT_REMOVED = "removed",
  ENCOUNTER_TIMELINE_EVENT_HIGHLIGHT = "highlight", ENCOUNTER_TIMELINE_EVENT_BLOCK_STATE_CHANGED = "blocked" }
for event, ev in pairs(EVENTS) do
  X.On(event, function(id)
    local isState = ev == "state"
    BossLog.Add("timeline", { ev = ev, id = X.Readable(id), state = isState and eventState(id) or nil,
      left = isState and timeLeft(id) or nil })
  end)
end
