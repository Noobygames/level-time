-- Bündel D: Flügel-Hinweis gegen den Flügel aus dem ersten Boss-Kill, je Lauf einmal ins Debug-Log.
local extractor = wow.loadExtractor()
wow.login({ level = 60 })
local Probe = extractor.PredictionProbe
local function lines()
  local found = {}
  for _, line in ipairs(addon.DebugLog.Lines()) do
    if line:find('"event":"prediction.wing"', 1, true) then found[#found + 1] = line end
  end
  return found
end
local bossWing = addon.InstanceBosses.BossWing
local confirmed
addon.InstanceBosses.BossWing = function() return confirmed end

local run = { mapID = 229, name = "Schwarzfelsspitze", wing = 1 }
Probe.CheckWing(run)
expect("ohne Kill nichts", #lines(), 0)
confirmed = 2
Probe.CheckWing(run)
expect("nach Kill eine Zeile", #lines(), 1)
expectTrue("falscher Hinweis erkannt", lines()[1]:find('"match":false', 1, true) ~= nil)
Probe.CheckWing(run)
expect("je Lauf einmal", #lines(), 1)
Probe.CheckWing({ mapID = 189, wing = 2 })
expectTrue("richtiger Hinweis", lines()[2]:find('"match":true', 1, true) ~= nil)
addon.InstanceBosses.BossWing = bossWing
