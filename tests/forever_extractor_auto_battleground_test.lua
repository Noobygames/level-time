-- Schlachtfeld-Prüfungen des Extractors laufen von selbst (bgTick, bgEnemyTarget, bgEnd, bgFlagDropped)
local extractor = wow.loadExtractor()
wow.login()
local state = wow.state

local function autoLines(name, trigger)
  local found = 0
  for _, line in ipairs(addon.DebugLog.Lines()) do
    if line:find('"name":"' .. name .. '"', 1, true) and line:find('"trigger":"' .. trigger .. '"', 1, true) then
      found = found + 1
    end
  end
  return found
end
local function settle() for _ = 1, 20 do wow.runTimers() end end

expectTrue("Extractor geladen", extractor.CheckReminders ~= nil)
state.instance = { name = "Warsongschlucht", type = "pvp" }
state.matchState = 3
wow.fire("PLAYER_ENTERING_WORLD")
settle()

wow.advance(61)
wow.update(61)
settle()
expect("bgTick", autoLines("LT619.bg.forecast", "bgTick"), 1)

state.units.target = { exists = true, isPlayer = true, isEnemy = true }
wow.fire("PLAYER_TARGET_CHANGED")
settle()
expect("bgEnemyTarget", autoLines("LT603.bg.enemy", "bgEnemyTarget"), 1)

wow.fire("CHAT_MSG_BG_SYSTEM_HORDE", "Der Flaggentraeger wurde getoetet, die Flagge wurde fallen gelassen!")
settle()
expect("bgFlagDropped", autoLines("LT671.bg.flagState", "bgFlagDropped"), 1)

wow.fire("PVP_MATCH_COMPLETE", 1, 600)
wow.advance(3)
settle()
expect("bgEnd", autoLines("LT620.bg.finalScore", "bgEnd"), 1)
expect("Eintraege je Partie", autoLines("LT596.bg.matchEntries", "bgEnd"), 1)

-- draußen nichts
state.instance = nil
wow.advance(301)
wow.fire("PLAYER_TARGET_CHANGED")
settle()
expect("draussen kein Ziel-Lauf", autoLines("LT603.bg.enemy", "bgEnemyTarget"), 1)
expect("keine Lua-Fehler", #wow.errors, 0)
