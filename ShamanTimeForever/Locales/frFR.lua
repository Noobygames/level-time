-- Texte frFR von Shaman Time Forever (nur eigene Texte; Engine-Texte: CooldownTime_Core/Locales); gepflegt mit go -C tools/locale run . -dir <abs>/ShamanTimeForever/Locales -file ... (make locale setzt -dir fest).
local _, ns = ...
if ns.INERT then return end
ns.locales.frFR = {
  OPTIONS_TAB_SHAMANTIMEFOREVER = "%s",
  STF_RULE_BLOODLUST = "Furie sanguinaire / Héroïsme",
  STF_RULE_CLEARCASTING = "Clairvoyance active",
  STF_RULE_ELEMENTAL_MASTERY = "Maîtrise élémentaire",
  STF_RULE_IMBUE = "Enchantement d'arme absent (Furie des vents, Langue de feu, ...)",
  STF_RULE_MAELSTROM = "Arme Maelstrom : 5 charges",
  STF_RULE_NATURES_SWIFTNESS = "Rapidité de la nature",
  STF_RULE_SHAMANISTIC_RAGE = "Rage chamanique",
  STF_RULE_SHIELD = "Bouclier manquant (Foudre, Eau)",
  STF_ANKH_TIP = "Réincarnation nécessite un ankh – encore %d dans vos sacs.",
  STF_RULE_ANKH = "Ankh presque épuisé",
  STF_INTRO = "Ensemble prêt à l'emploi pour les chamans dans WoW Forever : avertit d'un bouclier ou d'un enchantement d'arme manquant et affiche procs, charges de Maelstrom et recharges sous forme d'icônes et de barres.",
  STF_DISABLED_OTHER_CLASS = "Ce personnage n'est pas chaman : %s est désactivé pour lui dès le prochain chargement.",
}
