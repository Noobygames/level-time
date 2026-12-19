-- Schamanen-/Cooldown-Time-Prüfungen laufen von selbst, wenn ihre Situation eintritt (siehe CheckReminders.lua).
-- Alle Auslöser feuern nur für Schamanen; Drosselung (300 s, 12 Läufe) übernimmt CheckReminders.
local _, X = ...
local ns = X.LT
if not ns then return end
local DebugLog = X.DebugLog
local Reminders = X.CheckReminders
if not Reminders then return end

local DEBOUNCE_SECONDS = 2

local SITUATIONS = {
  ["LT725.cooldowns.groups"] = "shamanShock",
  ["LT720.sprites.slots"] = "shamanAura",
  ["LT754.glow.findButtons"] = "shamanAura",
  ["LT754.glow.combatReanchor"] = "shamanBarPage",
  ["LT663.auras.alertContainer"] = "shamanCombatStart",
  ["LT663.auras.combatTrace"] = "shamanSpells",
  ["LT798.cd.readyCurve"] = "shamanCdCombat",
  ["LT798.auras.containerStyle"] = "shamanAuraCombat",
  ["LT756.ct.icons"] = "shamanEditMode",
  ["LT668.sounds.fileIds"] = "login",
  ["LT668.sounds.lsm"] = "login",
}
for name, trigger in pairs(SITUATIONS) do DebugLog.SetWhen(name, { trigger = trigger }) end

local SHOCK_SPELLS = { [8042] = true, [8050] = true, [8056] = true, [196840] = true, [188389] = true, [188196] = true }

local function isShaman() return select(2, UnitClass("player")) == "SHAMAN" end
local function fire(trigger) if isShaman() then Reminders.Fire(trigger) end end

-- Auslöser höchstens einmal je Entprellzeit, Lauf kurz danach
local pending = {}
local function debounced(trigger)
  if pending[trigger] then return end
  pending[trigger] = true
  C_Timer.After(DEBOUNCE_SECONDS, function()
    pending[trigger] = nil
    fire(trigger)
  end)
end

X.On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spellId)
  if unit == "player" and not ns.IsSecret(spellId) and SHOCK_SPELLS[spellId] then debounced("shamanShock") end
end)

X.On("UNIT_AURA", function(unit)
  if unit ~= "player" then return end
  debounced(InCombatLockdown() and "shamanAuraCombat" or "shamanAura")
end)

local barPageInCombat = false
X.On("ACTIONBAR_PAGE_CHANGED", function() barPageInCombat = InCombatLockdown() and true or false end)
X.On("PLAYER_REGEN_ENABLED", function()
  if barPageInCombat then
    barPageInCombat = false
    fire("shamanBarPage")
  end
end)

X.On("PLAYER_REGEN_DISABLED", function() debounced("shamanCombatStart") end)
X.On("SPELL_UPDATE_COOLDOWN", function() if InCombatLockdown() then debounced("shamanCdCombat") end end)
X.On("SPELLS_CHANGED", function() debounced("shamanSpells") end)

local hooked = false
ns.OnLogin(function()
  fire("shamanSpells")
  if ns.EditMode and not hooked then
    hooked = true
    hooksecurefunc(ns.EditMode, "Enter", function() fire("shamanEditMode") end)
  end
end)
