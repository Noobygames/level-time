-- LT-660, WoW Forever: Leben ist geheim; Rand und Knopf-Rahmen bleiben gezeigt, ihre Alpha kommt ungelesen aus
-- UnitHealthPercent mit Stufenkurve (unter 10 % sichtbar, sonst 0). Beinahe-Tode bleiben aus.
local Emergency = addon.Emergency

local potionButton = CreateFrame("CheckButton", "ActionButton1")
potionButton.action = 1
wow.state.actions = { { "item", 929 } }

local function health(percent)
  wow.state.health = wow.state.healthMax * percent / 100
  wow.fire("UNIT_HEALTH", "player")
end
local function glow()
  return wow.findFrame(function(frame) return frame._parent == potionButton end)
end

wow.login({ level = 30 })
expectTrue("Forever: nur Anzeige", Emergency.IsDisplayOnly())
expectTrue("Forever: Schalter verfügbar", Emergency.IsAvailable())
expectTrue("Beinahe-Tode bleiben aus", not addon.NearDeath.IsAvailable())
addon.Set("emergencyHighlight", true)

health(50)
local edge = LevelTimerEmergency
expectTrue("Rand gezeigt", edge ~= nil and edge:IsShown())
expect("viel Leben: Rand unsichtbar", edge:GetAlpha(), 0)
expectTrue("Trank-Knopf markiert", glow() ~= nil and glow():IsShown())
expect("viel Leben: Rahmen unsichtbar", glow():GetAlpha(), 0)

health(10)
expect("an der Schwelle: Rand sichtbar", edge:GetAlpha(), 1)
expect("an der Schwelle: Rahmen sichtbar", glow():GetAlpha(), 1)
health(5)
expect("wenig Leben: sichtbar", edge:GetAlpha(), 1)
health(12)
expect("ohne Abstand sofort wieder aus", edge:GetAlpha(), 0)

-- Vorschau zeigt alles voll
Emergency.Preview()
expect("Vorschau: sichtbar", edge:GetAlpha(), 1)

wow.state.dead = true
wow.fire("PLAYER_DEAD")
expectTrue("tot: aus", not edge:IsShown())
wow.state.dead = false

addon.Set("emergencyHighlight", false)
expectTrue("Schalter aus: Rand weg", not edge:IsShown())
expect("keine Lua-Fehler", #wow.errors, 0)
