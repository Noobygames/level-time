-- Schlachtfeld-Prüfungen laufen von selbst, sobald ihre Situation eintritt (statt /lte check): nur in PvP-Instanzen,
-- ohne Battle Time (BattleTimeAPI) passiert nichts. Auslöser gehen an CheckReminders.Fire (Drosselung dort).
-- bgTick (alle 60 s im laufenden Spiel, nicht in der Vorbereitung), bgFlagsHeld (Tick mit Flaggenträger),
-- bgFlagDropped (Systemmeldung), bgEnemyTarget, bgGeneralTarget, bgOverview, bgEnd.
local _, X = ...
local ns = X.LT
if not ns then return end
local DebugLog = X.DebugLog
local Reminders = X.CheckReminders

local TICK_SECONDS = 60
local END_DELAY = 2  -- Battle Time schreibt den Verlaufseintrag im selben Ereignis; danach lesen
local DROP_WORDS = { "dropped", "fallen gelassen", "laiss", "ha soltado", "han soltado" }  -- Wortlaut je Sprache, grob
local BG_EVENTS = { "CHAT_MSG_BG_SYSTEM_ALLIANCE", "CHAT_MSG_BG_SYSTEM_HORDE", "CHAT_MSG_BG_SYSTEM_NEUTRAL" }

local WHEN = {
  ["LT595.bg.widgets"] = "bgTick", ["LT599.bg.flag"] = "bgTick", ["LT617.bg.ds"] = "bgTick",
  ["LT618.bg.announce"] = "bgTick", ["LT619.bg.forecast"] = "bgTick",
  ["LT603.bg.enemy"] = "bgEnemyTarget", ["LT626.bg.generalUnit"] = "bgGeneralTarget",
  ["LT671.bg.flagState"] = "bgFlagDropped", ["LT670.bg.carriers"] = "bgFlagsHeld",
  ["LT630.bg.map"] = "bgOverview",
  ["LT620.bg.finalScore"] = "bgEnd", ["LT621.bg.learned"] = "bgEnd", ["LT572.honor.currency"] = "bgEnd",
  ["LT596.bg.matchEntries"] = "bgEnd",
}

local function inPvp()
  local inInstance, kind = IsInInstance()
  return inInstance and kind == "pvp" and BattleTimeAPI ~= nil
end

local function fire(trigger) if inPvp() then Reminders.Fire(trigger, { instance = true }) end end

-- LT-596: genau ein Verlaufseintrag je Partie = Zahl der Einträge beim Betreten gegen die am Ende
local entriesBefore
DebugLog.AddCheck("LT596.bg.matchEntries", function()
  if not BattleTimeAPI then return { available = false, reason = "BattleTime not loaded" } end
  local now = #BattleTimeAPI.BattlegroundHistory.GetAll()
  return { before = entriesBefore, now = now, added = entriesBefore and now - entriesBefore or nil }
end)

for name, trigger in pairs(WHEN) do DebugLog.SetWhen(name, { trigger = trigger, instance = true }) end

local function hasUnit(unit) return not ns.IsSecret(UnitExists(unit)) and UnitExists(unit) end
local function isTrue(value) return not ns.IsSecret(value) and value and true or false end
local function isEnemy() return UnitIsEnemy ~= nil and isTrue(UnitIsEnemy("player", "target")) end

X.On("PLAYER_ENTERING_WORLD", function()
  if inPvp() then entriesBefore = entriesBefore or #BattleTimeAPI.BattlegroundHistory.GetAll() else entriesBefore = nil end
end)

X.On("PLAYER_TARGET_CHANGED", function()
  if not inPvp() or not hasUnit("target") then return end
  if isTrue(UnitIsPlayer("target")) and isTrue(isEnemy()) then
    fire("bgEnemyTarget")
  elseif not isTrue(UnitIsPlayer("target")) and isTrue(isEnemy()) then
    fire("bgGeneralTarget")  -- jeder feindliche NPC; die Prüfung selbst sagt, ob es ein General ist
  end
end)

for _, event in ipairs(BG_EVENTS) do
  X.On(event, function(text)
    if not inPvp() or type(text) ~= "string" or ns.IsSecret(text) then return end
    local lower = text:lower()
    for _, word in ipairs(DROP_WORDS) do
      if lower:find(word, 1, true) then return fire("bgFlagDropped") end
    end
  end)
end

X.On("PVP_MATCH_COMPLETE", function()
  C_Timer.After(END_DELAY, function() fire("bgEnd") end)
end)

ns.OnLogin(function()
  local overview = BattleTimeAPI and BattleTimeAPI.BattlegroundOverview
  if overview and not overview.autoHooked then
    overview.autoHooked = true
    hooksecurefunc(overview, "Show", function() if overview.IsShown() then fire("bgOverview") end end)
  end
end)

-- Ohne enabled-Prädikat (das würde nur bei RefreshTasks neu bewertet): die Bedingung prüft der Tick selbst
ns.Every(TICK_SECONDS, function()
  if not inPvp() or BattleTimeAPI.BattlegroundStatus.IsPreparing() then return end
  fire("bgTick")
  if #BattleTimeAPI.BattlegroundFlags.Dump().carriers > 0 then fire("bgFlagsHeld") end
end)
