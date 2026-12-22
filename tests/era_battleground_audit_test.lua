-- Classic Era ohne GetActiveMatchState (LT-812): eigener Startbalken aus START_TIMER (auch wenn Blizzards Countdown
-- ausgeblendet ist) und Siegprognose, sobald kein Countdown läuft und kein Sieger feststeht.
local state = wow.state
local L = addon.L
local Display = battleTime.BattlegroundDisplay
local timer = CreateFrame("Frame")
timer.type = 0
TimerTracker = { timerList = { timer } }
local function tick(s)
  wow.advance(s or 1)
  wow.update(s or 1)
end

wow.login({ level = 60 })
addon.Set("bgDisplay", true)
addon.Set("bgHideGameStart", true)
state.instance = { name = "Arathibecken", type = "pvp", instanceID = 529 }
wow.fire("PLAYER_ENTERING_WORLD", false, false)
state.uiWidgets = { { id = 7, type = 3, left = 1500, right = 1230, max = 2000 } }
wow.fire("START_TIMER", 0, 90, 120)
tick()
expect("Blizzards Countdown ausgeblendet", timer:GetAlpha(), 0)
expectTrue("eigener Startbalken dafür", Display.Text():find(L.BG_STATE_PREPARING, 1, true))
expect("keine Prognose im Countdown", #Display.ForecastLines(), 0)

tick(100)
battleTime.BattlegroundStatus.BaseState = function() return { held = { Alliance = 3, Horde = 2 }, assaults = {} } end
expectTrue("Prognose im laufenden Spiel", #Display.ForecastLines() > 0)
state.battlefieldWinner = 1
expect("keine Prognose nach dem Ende", #Display.ForecastLines(), 0)
expect("keine Lua-Fehler", #wow.errors, 0)
