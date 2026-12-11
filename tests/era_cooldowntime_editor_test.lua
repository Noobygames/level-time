-- Cooldown Time in Classic Era: Alarm-Editor und Waffen-Verzauberung über das globale GetWeaponEnchantInfo.
local alerts, config, rules = cooldownTime.AuraAlerts, cooldownTime.RuleConfig, cooldownTime.AuraRules
local state = wow.state

state.knownSpells = { [8232] = true }
wow.login({ class = "SHAMAN" })
wow.advance(1)
wow.update(1)

local function entry(id)
  for _, e in ipairs(alerts.State().rules) do
    if e.id == id then return e end
  end
end
local function tick() wow.advance(1) wow.update(1) end

expectTrue("Era: kein C_Item.GetWeaponEnchantInfo", not (C_Item and C_Item.GetWeaponEnchantInfo))
expectTrue("Imbue fehlt: Alarm", entry("shamanImbue").viewIconShown)
state.mainHandEnchant = true
tick()
expectTrue("Imbue da: kein Alarm", not entry("shamanImbue").viewIconShown)

-- Einstellung je Alarm gilt auch in Era
local imbue
for _, r in ipairs(rules.ForPlayer()) do
  if r.id == "shamanImbue" then imbue = r end
end
state.mainHandEnchant = false
config.Set(imbue, "cond", "target")
tick()
expectTrue("nur mit Ziel: ohne Ziel kein Alarm", not entry("shamanImbue").viewIconShown)
config.Reset(imbue)
tick()
expectTrue("Reset: Alarm wieder da", entry("shamanImbue").viewIconShown)
-- Zauber aus TBC/Wrath gibt es in Era nicht: kein Alarm, nicht im Editor
local wrath
for _, r in ipairs(rules.ForPlayer()) do
  if r.id == "shamanisticRage" then wrath = r end
end
expectTrue("Era: Schamanistische Wut nicht verfügbar", not rules.Available(wrath))
expect("keine Lua-Fehler", #wow.errors, 0)
