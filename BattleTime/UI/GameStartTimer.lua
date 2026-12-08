-- Blizzards großer Start-Countdown (Rahmen TimerTracker, Zeitgeber vom Typ PvPBeginTimer) ausblenden (LT-624):
-- nur solange unser Startbalken im Schlachtfeld-Fenster dasselbe zeigt (Einstellungen bgHideGameStart und bgBarStart,
-- Anzeige an). Nur Alpha 0 auf den Zeitgebern, nichts an Blizzards Rahmen oder Skripten wird ersetzt (taint-frei);
-- Alpha 1 kommt zurück, sobald die Bedingung entfällt oder die Option aus ist. Spielerzähler (Pull-Timer) bleiben sichtbar.
-- Sofort beim START_TIMER-Ereignis (Hook nach Blizzards Handler, vor dem nächsten Bild), danach im Ein-Sekunden-Takt.
local _, ns = ...
if ns.INERT then return end
local Status = ns.BattlegroundStatus

ns.RegisterDefaults({ settings = { bgHideGameStart = false, bgBarStart = true } })

local GameStartTimer = {}
ns.GameStartTimer = GameStartTimer

local BEGIN_TIMER = 0  -- Enum.StartTimerType.PvPBeginTimer
local UPDATE_SECONDS = 1
local hidden = {}  -- Zeitgeber, die wir auf Alpha 0 gesetzt haben

local function wantsHidden()
  return ns.db ~= nil and ns.db.bgHideGameStart == true and ns.db.bgBarStart == true
    and Status.IsEnabled() and Status.ShowsBattleground()
end

function GameStartTimer.Apply()
  local tracker = _G.TimerTracker
  if not (tracker and type(tracker.timerList) == "table") then return end
  local hide = wantsHidden()
  for _, timer in pairs(tracker.timerList) do
    if type(timer) == "table" and timer.SetAlpha then
      if hide and timer.type == BEGIN_TIMER then
        hidden[timer] = true
        timer:SetAlpha(0)
      elseif hidden[timer] then
        hidden[timer] = nil
        timer:SetAlpha(1)
      end
    end
  end
end

if _G.TimerTracker and _G.TimerTracker.HookScript then
  _G.TimerTracker:HookScript("OnEvent", function(_, event)
    if event == "START_TIMER" then ns.SafeCall(GameStartTimer.Apply) end
  end)
end

ns.Every(UPDATE_SECONDS, GameStartTimer.Apply, function() return next(hidden) ~= nil or wantsHidden() end)
ns.RegisterApply(GameStartTimer.Apply)
