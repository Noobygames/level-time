-- LT-808: Lua-Fehler landen von selbst im Debug-Log (ohne BugGrabber über den umhüllten Fehler-Handler), je Meldung
-- einmal; ours = Meldung nennt eines unserer Addons. Der alte Handler läuft weiter.
local extractor = wow.loadExtractor()
wow.login()
local function errorLines()
  local found = {}
  for _, line in ipairs(addon.DebugLog.Lines()) do
    if line:find('"event":"lua.error"', 1, true) then found[#found + 1] = line end
  end
  return found
end

local before = #wow.errors
geterrorhandler()("Interface/AddOns/LevelTimer/UI/Bar.lua:12: attempt to index nil")
expect("eine Zeile", #errorLines(), 1)
expectTrue("unser Addon erkannt", errorLines()[1]:find('"ours":true', 1, true) ~= nil)
expect("alter Handler lief", #wow.errors, before + 1)
geterrorhandler()("Interface/AddOns/LevelTimer/UI/Bar.lua:12: attempt to index nil")
expect("gleiche Meldung nur einmal", #errorLines(), 1)
geterrorhandler()("Interface/AddOns/Other/x.lua:1: boom")
expect("fremde Meldung auch", #errorLines(), 2)
expectTrue("fremd: ours false", errorLines()[2]:find('"ours":false', 1, true) ~= nil)
extractor.ResetErrorProbe()
wow.errors = {}  -- die Fehler oben waren gewollt
