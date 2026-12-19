-- Vorhersagen gegen das, was dann passiert (Bündel D): Flügel-Erkennung (History/InstanceWings.lua). Beim ersten
-- Boss-Kill eines Laufs in einer Karte mit Flügeln: Hinweis vor dem Kill (run.wing, nil = keiner) gegen den Flügel aus
-- den Kills (InstanceBosses.BossWing). Ins Debug-Log als event "prediction.wing", je Lauf einmal.
-- Schiffe und Flüge loggen ihre Vorhersage selbst ("predicted departure ... for <Strecke>", "landed ... (expected ...)");
-- die Auswertung aller drei macht tools/installer (make predictions).
local _, X = ...
local ns = X.LT
if not ns then return end
local DebugLog = X.DebugLog

local CHECK_DELAY = 1  -- Sekunden nach ENCOUNTER_END: InstanceBosses hat den Kill dann sicher im Lauf

local PredictionProbe = {}
X.PredictionProbe = PredictionProbe

local logged = setmetatable({}, { __mode = "k" })  -- [Lauf] = true

-- Für Tests öffentlich: Lauf prüfen und, wenn der Flügel durch einen Kill feststeht, einmal schreiben
function PredictionProbe.CheckWing(run)
  if not (DebugLog.IsEnabled() and type(run) == "table" and run.mapID) or logged[run] then return end
  local confirmed = ns.InstanceBosses.BossWing(run)
  if not confirmed then return end
  logged[run] = true
  DebugLog.Write({ area = "prediction", event = "prediction.wing", extra = { mapID = run.mapID, name = run.name,
    hint = run.wing, confirmed = confirmed, match = run.wing == confirmed } })
end

X.On("ENCOUNTER_END", function()
  C_Timer.After(CHECK_DELAY, function()
    PredictionProbe.CheckWing(ns.Instances.IsRunning() and ns.Instances.GetCurrentRun() or nil)
  end)
end)
