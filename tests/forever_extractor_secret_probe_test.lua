-- LT-808: Sonde für geheime Werte zählt IsSecret-Treffer je Lage und Aufrufstelle und schreibt sie beim Ladebildschirm.
local extractor = wow.loadExtractor()
wow.login({ level = 60 })
local function secretLines()
  local found = {}
  for _, line in ipairs(addon.DebugLog.Lines()) do
    if line:find('"event":"secret.counts"', 1, true) then found[#found + 1] = line end
  end
  return found
end

wow.state.instance = { type = "party", name = "Test" }
expect("geheim bleibt geheim", addon.IsSecret(wow.SECRET), true)
expect("lesbar bleibt lesbar", addon.IsSecret("Wolf"), false)
expect("Readable über die Sonde", addon.Readable(wow.SECRET), nil)
wow.fire("PLAYER_LEAVING_WORLD")
local lines = secretLines()
expect("eine Lage geschrieben", #lines, 1)
expectTrue("Lage Instanz außer Kampf", lines[1]:find('"situation":"idle:party"', 1, true) ~= nil)
expectTrue("zwei Treffer", lines[1]:find('"total":2', 1, true) ~= nil)
expectTrue("Aufrufstelle ist der Test", lines[1]:find("secret_probe_test.lua:", 1, true) ~= nil)
wow.fire("PLAYER_LEAVING_WORLD")
expect("leer: nichts Neues", #secretLines(), 1)
expectTrue("Flush vorhanden", extractor.FlushSecretProbe ~= nil)

-- Client-Format: Aufrufzeile als [string "@Pfad"]:Zeile, nicht die Definitionszeile in <...>
local realStack = debugstack
debugstack = function()
  return '[string "@Interface/AddOns/LevelTimer/Tracking/CritCounter.lua"]:140: in function ' ..
    '<Interface/AddOns/LevelTimer/Tracking/CritCounter.lua:137>'
end
addon.IsSecret(wow.SECRET)
debugstack = realStack
wow.fire("PLAYER_LEAVING_WORLD")
lines = secretLines()
expectTrue("Client-Stapel: Aufrufzeile", lines[#lines]:find('"site":"CritCounter.lua:140"', 1, true) ~= nil)
