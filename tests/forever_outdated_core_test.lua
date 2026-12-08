-- Veraltete Basis (Level Time Core mit zu kleiner API-Nummer): Level Time und Battle Time bleiben still, statt bei jeder
-- folgenden Datei mit Lua-Fehlern abzubrechen, und melden das (LT-635) einmal nach dem Login im Chat mit Anleitung.
expect("keine Lua-Fehler beim Laden", #wow.errors, 0)
local function warnings()
  local list = {}
  for _, line in ipairs(wow.printed) do
    if line:find("Level Time Core", 1, true) then table.insert(list, line) end
  end
  return list
end
expect("beim Laden noch keine Meldung", #warnings(), 0)
wow.login({ level = 20 })
expect("keine Lua-Fehler beim Login", #wow.errors, 0)
expect("direkt nach dem Login noch verzögert", #warnings(), 0)
wow.runTimers()  -- die Verzögerung nach dem Login
local lines = warnings()
expect("je Addon eine Meldung", #lines, 2)
expectTrue("Level Time genannt", lines[1]:find("Level Time:", 1, true) ~= nil or lines[2]:find("Level Time:", 1, true) ~= nil)
expectTrue("Battle Time genannt", lines[1]:find("Battle Time:", 1, true) ~= nil or lines[2]:find("Battle Time:", 1, true) ~= nil)
expectTrue("mit Anleitung", lines[1]:find("Update Level Time Core", 1, true) ~= nil)
wow.runTimers()
wow.fire("PLAYER_ENTERING_WORLD")
wow.runTimers()
expect("nicht erneut", #warnings(), 2)
