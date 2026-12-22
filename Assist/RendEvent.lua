-- Rend-Event im Oberen Schwarzfels (Karte 229): Zeit vom Beginn des Events bis zum Start des Kampfs gegen Rend und
-- Wellenzähler. Beginn = erster Ruf von Lord Victor Nefarius (Name enthält "Nefarius" in allen Sprachen), Ende =
-- ENCOUNTER_START 3063 (Forever und Era gleich). Eine Welle = ein Kampf von mindestens MIN_WAVE_SECONDS seit dem
-- Beginn; kürzere Kämpfe sind Nachzügler. Nach einem Wipe läuft das Event im Spiel weiter, die Uhr also auch; sie
-- endet mit Rend oder beim Verlassen der Instanz. Nach dem Ende startet Nefarius' Gerede kein neues Event, bis man die
-- Instanz verlassen hat. Über /reload und Verbindungsabbruch hängt der Stand am offenen Lauf (run.rend, Serverzeit);
-- nach mehr als RESTORE_SECONDS wird nichts mehr gemessen, statt eine falsche Zeit zu speichern. Die Dauern (letzte
-- MAX_TIMES) liegen kontoweit in ns.db.rendEventTimes. Der Tracker (UI/InstanceRunTracker.lua) liest nur
-- State/Average/Best.
local _, ns = ...

ns.RegisterDefaults({
  settings = {
    rendEventTimes = {},
  },
})

local RendEvent = {}
ns.RendEvent = RendEvent

local MAP_ID = 229
local REND_ENCOUNTER = 3063
local SPEAKER = "Nefarius"
local WAVES = 7   -- Quellen: sieben bis acht; Forever-Lauf 2026-12-18: 8 Kämpfe ab 15 s, einer davon geöffnete Welpeneier
local MIN_WAVE_SECONDS = 15
local MAX_TIMES = 20
local RESTORE_SECONDS = 5 * 60  -- wie InstanceCopy: so kurz nach dem Logout ist es sicher dieselbe Kopie

local startedAt, finishedSeconds, completedWaves, combatStart
local blocked  -- Stand verloren: Nefarius' nächster Ruf wäre nicht der Beginn
RendEvent.WAVES = WAVES

local function reset()
  startedAt, finishedSeconds, completedWaves, combatStart = nil, nil, 0, nil
  blocked = false
end
reset()

local function onYell(_, speaker)
  if startedAt or finishedSeconds or blocked or ns.IsSecret(speaker) or type(speaker) ~= "string" then return end
  if select(8, GetInstanceInfo()) ~= MAP_ID or not speaker:find(SPEAKER, 1, true) then return end
  startedAt, completedWaves = GetTime(), 0
  ns.Debug("instances", "Rend event started by %s", speaker)
end
ns.RegisterEvent("CHAT_MSG_MONSTER_YELL", onYell)
ns.RegisterEvent("CHAT_MSG_MONSTER_SAY", onYell)

ns.RegisterEvent("PLAYER_REGEN_DISABLED", function() combatStart = GetTime() end)
ns.RegisterEvent("PLAYER_REGEN_ENABLED", function()
  if not startedAt or not combatStart then return end
  local seconds = GetTime() - combatStart
  combatStart = nil
  if seconds >= MIN_WAVE_SECONDS then
    completedWaves = completedWaves + 1
    ns.Debug("instances", "Rend event wave %s done (%ss fight)", completedWaves, math.floor(seconds))
  else
    ns.Debug("instances", "Rend event fight of %ss ignored (straggler)", math.floor(seconds))
  end
end)

ns.RegisterEvent("ENCOUNTER_START", function(encounterID)
  if ns.IsSecret(encounterID) or encounterID ~= REND_ENCOUNTER or not startedAt then return end
  finishedSeconds = GetTime() - startedAt
  startedAt = nil
  local times = ns.db.rendEventTimes
  times[#times + 1] = finishedSeconds
  while #times > MAX_TIMES do table.remove(times, 1) end
  ns.Debug("instances", "Rend event finished after %ss, %s waves", math.floor(finishedSeconds), completedWaves)
end)

ns.OnLogout(function()
  local run = ns.Instances.GetCurrentRun()
  if run and (startedAt or finishedSeconds or blocked) then
    local now = GetServerTime()
    run.rend = { loggedOutAt = now, startedAt = startedAt and now - (GetTime() - startedAt), finished = finishedSeconds,
      waves = completedWaves }
  end
  reset()  -- der Client verwirft den Lua-Stand ohnehin
end)

-- Stand vom Logout übernehmen (nur im selben Lauf: ein neuer Lauf hat kein rend)
local function restore(run)
  local saved = run.rend
  run.rend = nil
  completedWaves, finishedSeconds = saved.waves, saved.finished
  local short = GetServerTime() - saved.loggedOutAt <= RESTORE_SECONDS
  if short and saved.startedAt then startedAt = GetTime() - (GetServerTime() - saved.startedAt) end
  blocked = not startedAt and not finishedSeconds
end

ns.RegisterEvent("PLAYER_ENTERING_WORLD", function()
  local inSpire = select(8, GetInstanceInfo()) == MAP_ID
  local run = ns.Instances.GetCurrentRun()
  if inSpire and run and run.rend then
    restore(run)
  elseif not inSpire and (startedAt or finishedSeconds or blocked) then
    ns.Debug("instances", "Rend event dropped (left the instance)")
    reset()
  end
end)

-- running, Zeit (Sekunden), Welle (laufende, höchstens WAVES), fertig (Dauer des beendeten Events) oder nil ohne Event
function RendEvent.State()
  if startedAt then
    return { running = true, elapsed = GetTime() - startedAt, wave = math.min(completedWaves + 1, WAVES) }
  end
  if finishedSeconds then return { running = false, elapsed = finishedSeconds, wave = WAVES, finished = finishedSeconds } end
end

function RendEvent.Average()
  local times = ns.db.rendEventTimes
  if #times == 0 then return nil end
  local sum = 0
  for _, seconds in ipairs(times) do sum = sum + seconds end
  return sum / #times
end

function RendEvent.Best()
  local best
  for _, seconds in ipairs(ns.db.rendEventTimes) do best = math.min(best or seconds, seconds) end
  return best
end
