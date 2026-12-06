-- Instanz-Reiter des Hauptfensters (Roadmap 219, aus TimerWindow.lua): automatisch zum Reiter Instanz wechseln
-- (Einstellung autoInstanceTab, im Schlachtfeld autoBattlegroundTab) und die Rückfrage zum Zurücksetzen des laufenden Instanz-Laufs
-- (Instances.ConfirmReset: Shift+Rechtsklick auf den Instanz-Reiter oder auf das Fenster im Bereich Instanz,
-- /lt resetinstance) sowie die Rückfrage für eine neue Session (ns.ConfirmNewSession: Shift+Rechtsklick auf den
-- Session-Reiter oder auf das Fenster im Bereich Session).
local _, ns = ...
local L = ns.L
local Widgets = ns.Widgets
local Stats = ns.Stats

---------------------------------------------------------------------------
-- Automatisch zum Reiter Instanz wechseln (Einstellung autoInstanceTab) bzw. im Schlachtfeld zum Reiter Schlachtfeld
-- (autoBattlegroundTab, derselbe dritte Reiter): beim Betreten hin, beim Verlassen zurück zum vorigen Reiter, außer
-- man hat inzwischen selbst gewechselt. Ein gemeinsamer Merker, da man nie in beidem zugleich ist.
---------------------------------------------------------------------------
local scopeBefore

local function switchIn(setting)
  if not ns.db[setting] or scopeBefore or ns.db.windowScope == Stats.INSTANCE then return end
  scopeBefore = ns.db.windowScope
  ns.Set("windowScope", Stats.INSTANCE)
end

local function switchBack(setting)
  local previous = scopeBefore
  scopeBefore = nil
  if ns.db.windowScope ~= Stats.INSTANCE then return end  -- man hat selbst gewechselt
  if previous then
    ns.Set("windowScope", previous)
  elseif ns.db[setting] then
    ns.Set("windowScope", Stats.LEVEL)  -- der Merker ging bei /reload in der Instanz verloren
  end
end

ns.InstanceCopy.OnEnter(function() switchIn("autoInstanceTab") end)
ns.InstanceCopy.OnLeave(function() switchBack("autoInstanceTab") end)

-- Schlachtfelder meldet InstanceCopy nicht (nur Dungeons): Betreten und Verlassen über PLAYER_ENTERING_WORLD
local inBattleground = false
ns.RegisterEvent("PLAYER_ENTERING_WORLD", function()
  local now = ns.BattlegroundStatus.IsInBattleground()
  if now and not inBattleground then
    switchIn("autoBattlegroundTab")
  elseif inBattleground and not now then
    switchBack("autoBattlegroundTab")
  end
  inBattleground = now
end)

---------------------------------------------------------------------------
-- Instanz-Lauf zurücksetzen
---------------------------------------------------------------------------
local RESET_INSTANCE_POPUP = ns.PopupKey("RESET_INSTANCE")

local confirmInstanceReset = Widgets.ConfirmPopup(RESET_INSTANCE_POPUP, "INSTANCE_RESET_CONFIRM", function()
  if ns.Instances.ResetCurrent() then ns.Print(L.INSTANCE_RESET_DONE) end
end)

function ns.Instances.ConfirmReset()
  local run = ns.Instances.GetCurrentRun()
  if not run then
    ns.Print(L.INSTANCE_RESET_NONE)
    return
  end
  confirmInstanceReset(run.name)
end

---------------------------------------------------------------------------
-- Neue Session (beendet und archiviert die laufende): vom Fenster aus nur nach Rückfrage; /lt newsession bleibt ohne
---------------------------------------------------------------------------
local confirmNewSession = Widgets.ConfirmPopup(ns.PopupKey("SESSION_RESET"), "SESSION_RESET_CONFIRM",
  function() ns.StartNewSession() end)

function ns.ConfirmNewSession()
  confirmNewSession(ns.Format.Duration(Stats.GetSeconds(Stats.SESSION) or 0))
end
