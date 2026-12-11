-- Siegprognose für Basen-Schlachtfelder (Arathibecken, Darkspear Islands; LT-619, deckt LT-598 "Sieg in X Min" ab).
-- Idee wie bei Fojji (FojjiCore_Battlegrounds/Match.lua, Predict): aus Punktestand, gehaltenen Basen und der Punkte-Rate
-- je Anzahl gehaltener Basen ausrechnen, wer das Ziel zuerst erreicht; laufende Eroberungen geben ihre Basis am Ende
-- ihrer Zeit an den Angreifer und ändern ab dann die Raten. Dazu der Endstand und "braucht N Basen zum Drehen".
--   Predict(input)  reine Rechnung ohne Spieldaten (Szenario forever_battleground_forecast)
--   Current()       Prognose aus den Spieldaten: Spielstand (BattlegroundStatus.TeamScores), Basen und Eroberungen
--                   (BaseState), Raten zuerst gelernt (BattlegroundLearned.Rate), sonst die Tabelle unten.
local _, ns = ...
if ns.INERT then return end

local BattlegroundForecast = {}
ns.BattlegroundForecast = BattlegroundForecast

local ALLIANCE, HORDE = "Alliance", "Horde"
-- Rückfall je Schlachtfeld-Schlüssel: Siegpunkte, Zahl der Basen, Rundung des Endstands (Punkte kommen in Schritten) und
-- Punkte je Sekunde nach Anzahl gehaltener Basen (Arathibecken: 10 Punkte alle 12/9/6/3 Sekunden, bei 5 Basen 30 je
-- Sekunde; Darkspear Islands 1/1,5/2/10 je Sekunde; beide wie FojjiCore_Battlegrounds/Init.lua BG.Defs.pace)
local DEFAULTS = {
  ab = { goal = 2000, bases = 5, step = 10, pace = { [0] = 0, 10 / 12, 10 / 9, 10 / 6, 10 / 3, 30 } },
  ds = { goal = 2000, bases = 4, step = 1, pace = { [0] = 0, 1, 1.5, 2, 10 } },
}

local function other(faction)
  return faction == ALLIANCE and HORDE or ALLIANCE
end

local function secondsToGoal(score, goal, rate)
  return rate > 0 and (goal - score) / rate or math.huge
end

-- Endstand des Unterlegenen zum Zeitpunkt des Siegs: auf die Punkteschritte abgerundet, nie das Ziel selbst
local function finalScore(score, rate, seconds, goal, step)
  return math.min(goal - 1, math.floor((score + rate * seconds) / step) * step)
end

-- input = { goal, step, bases (Zahl der Basen), scores = { Alliance, Horde }, held = { Alliance, Horde },
--   assaults = { { seconds, attacker } } (Restzeit bis die Basis an den Angreifer geht), rate = function(held) -> Punkte/s }
-- Ergebnis: { side (Sieger), left (Sekunden bis zum Sieg), Alliance, Horde (Endstand), goal, need, done }; nil, wenn
-- niemand mehr Punkte macht. need = Zahl Basen, die der Unterlegene von jetzt an halten müsste, um zu drehen (nil, wenn er
-- sie schon hält oder auch alle nicht reichen). done = das Ziel ist schon erreicht.
function BattlegroundForecast.Predict(input)
  local goal = input.goal
  local score = { [ALLIANCE] = input.scores[ALLIANCE], [HORDE] = input.scores[HORDE] }
  if score[ALLIANCE] >= goal or score[HORDE] >= goal then
    local side = score[ALLIANCE] >= score[HORDE] and ALLIANCE or HORDE
    return { side = side, left = 0, goal = goal, done = true, [ALLIANCE] = score[ALLIANCE], [HORDE] = score[HORDE] }
  end
  local held = { [ALLIANCE] = input.held[ALLIANCE], [HORDE] = input.held[HORDE] }
  local due = {}
  for _, assault in ipairs(input.assaults or {}) do table.insert(due, assault) end
  table.sort(due, function(a, b) return a.seconds < b.seconds end)
  local now = 0
  for index = 0, #due do
    local rate = { [ALLIANCE] = input.rate(held[ALLIANCE]), [HORDE] = input.rate(held[HORDE]) }
    local toAlliance = secondsToGoal(score[ALLIANCE], goal, rate[ALLIANCE])
    local toHorde = secondsToGoal(score[HORDE], goal, rate[HORDE])
    local win = math.min(toAlliance, toHorde)
    local nextAt = due[index + 1] and due[index + 1].seconds or math.huge
    if win == math.huge and nextAt == math.huge then return nil end
    if now + win <= nextAt then
      local side = toAlliance <= toHorde and ALLIANCE or HORDE
      local behind = other(side)
      local result = { side = side, left = now + win, goal = goal }
      result[side] = goal
      result[behind] = finalScore(score[behind], rate[behind], win, goal, input.step)
      for count = 1, input.bases do
        local mine = secondsToGoal(input.scores[behind], goal, input.rate(count))
        local theirs = secondsToGoal(input.scores[side], goal, input.rate(input.bases - count))
        if mine < theirs then
          result.need = count > input.held[behind] and count or nil
          break
        end
      end
      return result
    end
    local elapsed = nextAt - now
    score[ALLIANCE], score[HORDE] = score[ALLIANCE] + rate[ALLIANCE] * elapsed, score[HORDE] + rate[HORDE] * elapsed
    now = nextAt
    local attacker = due[index + 1].attacker
    held[attacker] = held[attacker] + 1
  end
  return nil
end

-- Prognose für das aktuelle Schlachtfeld (Arathibecken, Darkspear Islands, Vorschau eingeschlossen); nil ohne lesbaren
-- Stand, ohne Rate oder in anderen Schlachtfeldern.
function BattlegroundForecast.Current()
  local Status = ns.BattlegroundStatus
  local key = Status.SettingsKey()
  local defaults = key and DEFAULTS[key]
  if not defaults then return nil end
  local scores = Status.ShownScores()
  if not (scores and scores[ALLIANCE] and scores[HORDE]) then return nil end
  local state = Status.BaseState()
  local function rate(held)
    local learned = ns.BattlegroundLearned.Rate(key, held)
    if learned then return learned end
    return defaults.pace[held] or defaults.pace[defaults.bases]
  end
  return BattlegroundForecast.Predict({
    goal = scores.goal or defaults.goal, step = defaults.step, bases = defaults.bases, scores = scores,
    held = state.held, assaults = state.assaults, rate = rate,
  })
end
