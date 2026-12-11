-- LT-658, WoW Forever: Gift/Waffenöl auf der Haupthand über C_Item.GetWeaponEnchantInfo (das globale
-- GetWeaponEnchantInfo fehlt dort ohne Deprecation-CVar).
local ClassBuffs = addon.ClassBuffs

wow.state.spellNames[8681] = "Sofortwirkendes Gift"
wow.login({ level = 20 })
wow.state.class = "ROGUE"
wow.state.knownSpells = { [8681] = true }

local poisons
for _, reminder in ipairs(ClassBuffs.REMINDERS) do
  if reminder.setting == "remindPoisons" then poisons = reminder end
end

expect("globales GetWeaponEnchantInfo fehlt", GetWeaponEnchantInfo, nil)
expect("ohne Gift", ClassBuffs.IsMissing(poisons), true)
wow.state.mainHandEnchant = true
expect("Gift auf der Waffe", ClassBuffs.IsMissing(poisons), false)
