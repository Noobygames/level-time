-- Texte frFR von Cooldown Time (nur eigene Texte; Engine-Texte: CooldownTime_Core/Locales); gepflegt mit make locale ARGS="-dir CooldownTime/Locales -file ...".
local _, ns = ...
if ns.INERT then return end
ns.locales.frFR = {
  CT_RULE_CLEARCASTING = "Clairvoyance active",
  CT_RULE_MAELSTROM = "Arme Maelstrom : 5 charges",
  CT_RULE_SHIELD = "Bouclier manquant (Foudre, Eau, Terre)",
  OPTIONS_TAB_COOLDOWNTIME = "%s",
  CT_RULE_BLOODLUST = "Furie sanguinaire / Héroïsme",
  CT_RULE_ELEMENTAL_MASTERY = "Maîtrise élémentaire",
  CT_RULE_IMBUE = "Enchantement d'arme absent (Furie des vents, Langue de feu, ...)",
  CT_RULE_NATURES_SWIFTNESS = "Rapidité de la nature",
  CT_RULE_SHAMANISTIC_RAGE = "Rage chamanique",
  CT_CLASS_CLAIMED = "Votre classe est gérée par %s, Cooldown Time n'affiche rien ici.",
}
