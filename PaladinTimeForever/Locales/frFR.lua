-- Texte frFR von Paladin Time Forever (nur eigene Texte; Engine-Texte: CooldownTime_Core/Locales); gepflegt mit go -C tools/locale run . -dir <abs>/PaladinTimeForever/Locales -file ... (make locale setzt -dir fest).
local _, ns = ...
if ns.INERT then return end
ns.locales.frFR = {
  OPTIONS_TAB_PALADINTIMEFOREVER = "%s",
  PTF_DISABLED_OTHER_CLASS = "Ce personnage n'est pas un paladin : %s est désactivé pour lui à partir du prochain chargement.",
  PTF_INTRO = "Ensemble prêt à l'emploi pour les paladins dans WoW Forever : avertit si le sceau, l'aura ou la bénédiction manque et affiche Vengeance, les échos de sceau, les procs et les temps de recharge en icônes et en barres.",
  PTF_RULE_AURA = "Aura manquante (Dévotion, Vindicte, ...)",
  PTF_RULE_BLESSING = "Bénédiction manquante (Puissance, Sagesse, Rois)",
  PTF_RULE_BULWARK = "Rempart de templier",
  PTF_RULE_DIVINE_FAVOR = "Faveur divine",
  PTF_RULE_DIVINE_PROTECTION = "Protection divine",
  PTF_RULE_DIVINE_SHIELD = "Bouclier divin",
  PTF_RULE_ECHOES = "Courroux descellé : 3 échos de sceau",
  PTF_RULE_HOLY_SHIELD = "Bouclier sacré",
  PTF_RULE_INFUSION = "Imprégnation de lumière : Lumière sacrée plus rapide",
  PTF_RULE_RECKONING = "Rétribution : 4 attaques supplémentaires",
  PTF_RULE_REDOUBT = "Redoute",
  PTF_RULE_RIGHTEOUS_FURY = "Fureur vertueuse manquante (tanks)",
  PTF_RULE_SEAL = "Sceau manquant (en combat)",
  PTF_RULE_SYMBOL = "Symboles des rois bientôt épuisés",
  PTF_RULE_VENGEANCE = "Vengeance : 5 cumuls",
  PTF_SYMBOL_TIP = "Les bénédictions supérieures demandent un Symbole des rois – il en reste %d dans vos sacs.",
}
