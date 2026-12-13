-- Texte enUS von Cooldown Time (nur eigene Texte; Engine-Texte: CooldownTime_Core/Locales); gepflegt mit make locale ARGS="-dir CooldownTime/Locales -file ...".
local _, ns = ...
if ns.INERT then return end
ns.locales.enUS = {
  CT_RULE_CLEARCASTING = "Clearcasting active",
  CT_RULE_MAELSTROM = "Maelstrom Weapon: 5 stacks",
  CT_RULE_SHIELD = "Shield missing (Lightning, Water, Earth)",
  OPTIONS_TAB_COOLDOWNTIME = "%s",
  CT_RULE_BLOODLUST = "Bloodlust / Heroism",
  CT_RULE_ELEMENTAL_MASTERY = "Elemental Mastery",
  CT_RULE_IMBUE = "Weapon imbue missing (Windfury, Flametongue, ...)",
  CT_RULE_NATURES_SWIFTNESS = "Nature's Swiftness",
  CT_RULE_SHAMANISTIC_RAGE = "Shamanistic Rage",
  CT_CLASS_CLAIMED = "Your class is handled by %s, Cooldown Time shows nothing here.",
}
