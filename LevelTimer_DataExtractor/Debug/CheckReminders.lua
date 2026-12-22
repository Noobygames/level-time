-- Prüfungen mit Situation laufen von selbst (LT-290, seit LT-808 ohne Fenster und ohne "Ausgeführt"-Knopf): tritt die
-- Situation ein (DebugLog.SetWhen / dritter Parameter von AddCheck: { trigger = "...", flavor = "forever",
-- instance = true }), schreibt der Extractor die passenden Prüfungen ins Debug-Log; jede Zeile trägt den Auslöser
-- (trigger). Damit das Log in Dungeons nicht nach jedem Kampf wächst: je Prüfung höchstens alle MIN_SECONDS und
-- höchstens MAX_RUNS je Sitzung (when.minSeconds ersetzt MIN_SECONDS, z.B. 0 für jeden Bosskill). Läuft gerade ein
-- Durchgang (/lt debug check), wird kurz darauf erneut versucht.
-- Trigger: login, instance, bossKill (nach dem Kampf), afterCombat, lfgOpen, bookRead, levelUp, worldMapOpen.
local _, X = ...
local ns = X.LT
if not ns then return end
local L = X.L
local DebugLog = X.DebugLog
local Client = ns.Client

local Reminders = {}
X.CheckReminders = Reminders

local MIN_SECONDS = 300
local MAX_RUNS = 12
local RETRY_SECONDS = 1
local LFG_FRAMES = { "LFGParentFrame", "PVEFrame" }

-- Situationen der bestehenden Prüfungen (Prüfungen ohne Situation brauchen keine)
local SITUATIONS = {
  ["LT273.questmarks.instance"] = { trigger = "instance" },
  ["LT285.damageMeter.api"] = { trigger = "bossKill" },
  ["LT321.bossKills.sources"] = { trigger = "bossKill", minSeconds = 0 },
  ["LT271.lfg.finder"] = { trigger = "lfgOpen" },
  ["LT271.lfg.encounters"] = { trigger = "lfgOpen" },
  ["LT271.lfg.languages"] = { trigger = "lfgOpen" },
  ["LT287.books.collected"] = { trigger = "bookRead" },
  ["LT279.kills.events"] = { trigger = "afterCombat", instance = true },
  ["LT267.combatlog.api"] = { trigger = "afterCombat" },
  ["LT708.raid.capture"] = { trigger = "afterCombat", instance = true },
  ["LT708.raid.timelineLive"] = { trigger = "afterCombat", instance = true },
  ["LT708.raid.restrictions"] = { trigger = "afterCombat", instance = true },
  ["LT708.raid.castIdentity"] = { trigger = "afterCombat", instance = true },
  ["LT708.raid.bossUnits"] = { trigger = "afterCombat", instance = true },
  ["LT708.raid.bossEmote"] = { trigger = "afterCombat", instance = true },
  ["LT708.raid.targetSwap"] = { trigger = "afterCombat", instance = true },
  ["LT708.raid.auraSound"] = { trigger = "afterCombat", instance = true },
  ["LT52.combatlog.guid"] = { trigger = "afterCombat", instance = true },  -- LT-278: unitCasts
  ["LT252.map.zoneLevels"] = { trigger = "worldMapOpen" },
}
for name, when in pairs(SITUATIONS) do DebugLog.SetWhen(name, when) end

local runs = {}     -- [Prüfung] = Läufe dieser Sitzung
local lastRun = {}  -- [Prüfung] = GetTime() des letzten Laufs

local function applies(when, inInstance)
  if when.flavor and when.flavor ~= Client.Flavor() then return false end
  return not when.instance or inInstance
end

-- Prüfungen dieses Triggers (oder aller, trigger = nil), die jetzt laufen dürfen
function Reminders.Due(trigger, inInstance)
  local list, now = {}, GetTime()
  for _, check in ipairs(DebugLog.Checks()) do
    local when = check.when
    if when and (trigger == nil or when.trigger == trigger) and applies(when, inInstance)
      and (runs[check.name] or 0) < MAX_RUNS and now - (lastRun[check.name] or -math.huge) >= (when.minSeconds or MIN_SECONDS) then
      list[#list + 1] = check
    end
  end
  return list
end

local function runDue(trigger, inInstance)
  if not DebugLog.IsEnabled() then return end
  local list = Reminders.Due(trigger, inInstance)
  if #list == 0 then return end
  if not DebugLog.RunSome(list, trigger) then
    return C_Timer.After(RETRY_SECONDS, function() runDue(trigger, inInstance) end)
  end
  local now = GetTime()
  for _, check in ipairs(list) do
    runs[check.name] = (runs[check.name] or 0) + 1
    lastRun[check.name] = now
  end
end

-- Situation ist eingetreten; context.instance = Spieler ist in einer Instanz
function Reminders.Fire(trigger, context)
  local inInstance = context and context.instance
  if inInstance == nil then inInstance = (IsInInstance()) and true or false end
  runDue(trigger, inInstance)
end

-- /lt debug pending: Prüfungen mit Situation und wie oft sie in dieser Sitzung von selbst liefen
function Reminders.PrintPending()
  local any = false
  for _, check in ipairs(DebugLog.Checks()) do
    if check.when then
      any = true
      X.DebugPrint("pending", L.PENDING_LINE, check.name, check.when.trigger, runs[check.name] or 0)
    end
  end
  if not any then X.DebugPrint("pending", L.PENDING_NONE) end
end

---------------------------------------------------------------------------
-- Auslöser
---------------------------------------------------------------------------
local bossKilled = false
local hooked = {}  -- Rahmen, deren OnShow schon hängt (OnLogin kann mehrfach laufen)

ns.OnLogin(function()
  if LevelTimerDebugLog then LevelTimerDebugLog.reminder, LevelTimerDebugLog.lastCheckRun = nil, nil end  -- altes Fenster
  Reminders.Fire("login")
  for _, name in ipairs(LFG_FRAMES) do
    local frame = _G[name]
    if frame and frame.HookScript and not hooked[name] then
      hooked[name] = true
      frame:HookScript("OnShow", function() Reminders.Fire("lfgOpen") end)
    end
  end
  if ns.LFGWindow and not hooked.LFGWindow then
    hooked.LFGWindow = true
    hooksecurefunc(ns.LFGWindow, "Show", function() Reminders.Fire("lfgOpen") end)
  end
  if WorldMapFrame and WorldMapFrame.HookScript and not hooked.WorldMapFrame then
    hooked.WorldMapFrame = true
    WorldMapFrame:HookScript("OnShow", function() Reminders.Fire("worldMapOpen") end)
  end
end)

ns.OnLevelStarted(function() Reminders.Fire("levelUp") end)
X.On("PLAYER_ENTERING_WORLD", function()
  if IsInInstance() then Reminders.Fire("instance", { instance = true }) end
end)
X.On("ITEM_TEXT_BEGIN", function() Reminders.Fire("bookRead") end)
-- ENCOUNTER_END und BOSS_KILL melden denselben Kill; Bosskill-Prüfungen haben keinen Mindestabstand (minSeconds = 0)
local SAME_KILL_SECONDS = 10
local killFiredAt = -SAME_KILL_SECONDS
local function fireBossKill(context)
  if GetTime() - killFiredAt < SAME_KILL_SECONDS then return end
  killFiredAt = GetTime()
  Reminders.Fire("bossKill", context)
end

-- Der Kampf kann schon vorbei sein (tot, oder das Ereignis kommt nach PLAYER_REGEN_ENABLED): dann sofort
local function onBossKill()
  if InCombatLockdown() then
    bossKilled = true
  else
    fireBossKill()
  end
end
X.On("ENCOUNTER_END", function(_, _, _, _, success) if X.Readable(success) == 1 then onBossKill() end end)
X.On("BOSS_KILL", onBossKill)
X.On("PLAYER_REGEN_ENABLED", function()
  local context = { instance = IsInInstance() and true or false }
  Reminders.Fire("afterCombat", context)
  if bossKilled then
    bossKilled = false
    fireBossKill(context)
  end
end)
