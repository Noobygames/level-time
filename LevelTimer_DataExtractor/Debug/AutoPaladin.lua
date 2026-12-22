-- Prüfungen zu Paladin Time Forever (LT-829), laufen von selbst: kennt der Client die Spell-IDs des Sets, welche davon hat
-- der Spieler gelernt, und welche eigenen Buffs (ID, Stapel, Dauer) trägt ein Paladin wirklich. Procs und Stapel sind im
-- Kampf geheim; direkt nach dem Kampf laufen sie noch und sind lesbar.
local _, X = ...
local ns = X.LT
if not ns then return end
local DebugLog = X.DebugLog
local Reminders = X.CheckReminders
local call = DebugLog.Probe.call
local plain, chunked = DebugLog.Helpers.plain, DebugLog.Helpers.chunked

local MAX_BUFFS = 40
local SETTLE_SECONDS = 10

local function isPaladin() return select(2, UnitClass("player")) == "PALADIN" end

local function spellLine(source, spellId)
  return { set = source, id = spellId, name = plain(call("C_Spell.GetSpellName", spellId)),
    known = ns.Client.KnowsSpell(spellId) and true or false }
end

DebugLog.AddCheck("LT829.paladin.spells", function()
  local ptf = PaladinTimeForeverAPI
  if not ptf or not isPaladin() then return { available = false } end
  local lines = {}
  for _, rule in ipairs(ptf.ClassSets.ForPlayer("rules")) do
    for _, spellId in ipairs(rule.spellIDs) do lines[#lines + 1] = spellLine(rule.id, spellId) end
  end
  for _, ranks in ipairs(ptf.ClassSets.ForPlayer("cooldowns")) do
    for _, spellId in ipairs(ranks) do lines[#lines + 1] = spellLine("cooldown", spellId) end
  end
  return { available = true, spells = chunked(lines) }
end, { trigger = "paladinSettled", minSeconds = 0 })

local seen = {}  -- [Spell-ID] = { name, höchste Stapel, Ladungen, Dauer }

local function readBuffs()
  if call("C_Secrets.ShouldAurasBeSecret") == true then return end
  for index = 1, MAX_BUFFS do
    local aura = call("C_UnitAuras.GetAuraDataByIndex", "player", index, "HELPFUL")
    if type(aura) ~= "table" then return end
    local id, stacks = aura.spellId, aura.applications
    if not (ns.IsSecret(id) or ns.IsSecret(stacks)) and type(id) == "number" then
      local known = seen[id]
      seen[id] = { id = id, name = plain(aura.name), stacks = math.max(stacks or 0, known and known.stacks or 0),
        charges = plain(aura.charges), duration = plain(aura.duration) }
    end
  end
end

DebugLog.AddCheck("LT829.paladin.auras", function()
  local lines = {}
  for _, aura in pairs(seen) do lines[#lines + 1] = aura end
  table.sort(lines, function(a, b) return a.id < b.id end)
  return { buffs = chunked(lines) }
end, { trigger = "paladinCombatEnd" })

X.On("UNIT_AURA", function(unit)
  if unit == "player" and isPaladin() then readBuffs() end
end)
X.On("PLAYER_REGEN_ENABLED", function()
  if not isPaladin() then return end
  C_Timer.After(0, function()
    readBuffs()
    Reminders.Fire("paladinCombatEnd")
  end)
end)

ns.OnLogin(function()
  if isPaladin() then C_Timer.After(SETTLE_SECONDS, function() Reminders.Fire("paladinSettled") end) end
end)
