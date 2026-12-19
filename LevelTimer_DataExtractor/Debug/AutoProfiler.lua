-- Profiler von selbst (Grundsatz: automatisch sammeln): wächst der Speicher von Level Time seit dem Login um mehr als
-- GROWTH_KB, misst der Profiler (Debug/Profiler.lua) RUN_SECONDS lang jeden Handler samt Speicherzuwachs und schreibt
-- alle Einträge ins Debug-Log (area "perf", key/ms/count/kb), ohne Chat. Höchstens MAX_RUNS je Sitzung, nie, wenn der
-- Profiler schon von Hand läuft. Anlass: im Spiel 30 -> 150 MB Müll in 10 Minuten beim Leveln (Kampf).
local _, X = ...
local ns = X.LT
if not ns then return end
local DebugLog, Profiler = X.DebugLog, X.Profiler

local ADDON = "LevelTimer"
local CHECK_SECONDS = 60
local GROWTH_KB = 40 * 1024
local RUN_SECONDS = 300
local MAX_RUNS = 2

local AutoProfiler = {}
X.AutoProfiler = AutoProfiler

local baseline, runs, running = nil, 0, false

local function memoryKB()
  if type(UpdateAddOnMemoryUsage) ~= "function" or type(GetAddOnMemoryUsage) ~= "function" then return nil end
  UpdateAddOnMemoryUsage()
  local ok, kilobytes = pcall(GetAddOnMemoryUsage, ADDON)
  return ok and type(kilobytes) == "number" and kilobytes or nil
end

local function stop()
  running = false
  Profiler.LogResults()
  Profiler.SetEnabled(false)
  DebugLog.Write({ area = "perf", event = "perf.autoProfile", extra = { phase = "stop", kilobytes = memoryKB() } })
end

-- Für Tests öffentlich: einmal prüfen und bei Bedarf einen Lauf starten
function AutoProfiler.Check()
  if running or runs >= MAX_RUNS or not (DebugLog.IsEnabled() and Profiler.IsAvailable()) or Profiler.IsEnabled() then
    return
  end
  local now = memoryKB()
  if not now then return end
  -- Basis = kleinster gesehener Wert (nach einem Aufräumen des Garbage Collectors)
  if not baseline or now < baseline then baseline = now end
  if now - baseline < GROWTH_KB then return end
  runs, running = runs + 1, true
  DebugLog.Write({ area = "perf", event = "perf.autoProfile",
    extra = { phase = "start", kilobytes = now, baseline = baseline, run = runs } })
  Profiler.SetEnabled(true)
  C_Timer.After(RUN_SECONDS, stop)
end

ns.OnLogin(function() baseline = memoryKB() end)
ns.Every(CHECK_SECONDS, function() pcall(AutoProfiler.Check) end)
