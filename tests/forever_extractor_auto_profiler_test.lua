-- Profiler startet von selbst, wenn der Speicher von Level Time stark wächst, und schreibt nach dem Lauf ins Debug-Log.
local memory = 30 * 1024
UpdateAddOnMemoryUsage = function() end
GetAddOnMemoryUsage = function(name) return name == "LevelTimer" and memory or 0 end
local extractor = wow.loadExtractor()
wow.login({ level = 20 })
local Auto, Profiler = extractor.AutoProfiler, extractor.Profiler
local function count(text)
  local found = 0
  for _, line in ipairs(addon.DebugLog.Lines()) do
    if line:find(text, 1, true) then found = found + 1 end
  end
  return found
end

memory = 25 * 1024  -- Aufräumen: neue Basis
Auto.Check()
memory = 60 * 1024
Auto.Check()
expect("unter Schwelle kein Lauf", Profiler.IsEnabled(), false)
memory = 70 * 1024
Auto.Check()
expect("über Schwelle läuft der Profiler", Profiler.IsEnabled(), true)
expect("Start im Log", count('"phase":"start"'), 1)
wow.advance(301)
wow.runTimers()
expect("nach dem Lauf aus", Profiler.IsEnabled(), false)
expect("Stopp im Log", count('"phase":"stop"'), 1)
expectTrue("Ergebnisse im Log", count('"area":"perf","keys"') + count('"keys":') >= 1)
Auto.Check()
Auto.Check()
Auto.Check()
expect("höchstens zwei Läufe", count('"phase":"start"'), 2)
