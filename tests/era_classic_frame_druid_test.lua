-- Druiden-Manaleiste (druidManaBar, Classic): nur in Gestalten ohne Mana, Werte aus UnitPower(Mana), geheim = aus
local powerType = 0
function UnitPowerType() return powerType end
wow.state.class = "DRUID"
wow.state.power, wow.state.powerMax = 300, 1000
wow.login()
local created = { count = 0 }
local createPlain = CreateFrame
CreateFrame = function(kind, ...)
  if kind == "StatusBar" then created.count = created.count + 1 end
  return createPlain(kind, ...)
end
wow.state.combatLockdown = true
addon.Set("druidManaBar", true)
addon.Set("druidManaBar", false)
wow.state.combatLockdown = false
addon.Set("druidManaBar", true)
wow.state.combatLockdown = true
wow.fire("PLAYER_REGEN_ENABLED")
wow.state.combatLockdown = false
expect("nur eine Leiste", created.count, 1)
addon.Set("druidManaBar", false)
expectTrue("Druide im Classic-Rahmen", addon.DruidManaBar.IsAvailable())

addon.Set("druidManaBar", true)
local bar = addon.DruidManaBar.Bar()
expect("Normalgestalt: versteckt", bar:IsShown(), false)
powerType = 1  -- Wut (Bär)
wow.fire("UPDATE_SHAPESHIFT_FORM")
expectTrue("Bärengestalt: sichtbar", bar:IsShown())
expect("Mana-Wert", bar.text:GetText(), "300 / 1000")
wow.state.power = 450
wow.fire("UNIT_POWER_UPDATE", "player", "MANA")
expect("aktualisiert", bar.text:GetText(), "450 / 1000")
wow.state.power = wow.SECRET
wow.fire("UNIT_POWER_UPDATE", "player", "MANA")
expect("geheim: versteckt", bar:IsShown(), false)
wow.state.power = 450
addon.Set("druidManaBar", false)
expect("aus: versteckt", bar:IsShown(), false)
