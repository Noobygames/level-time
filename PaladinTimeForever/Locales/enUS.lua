-- Texte enUS von Paladin Time Forever (nur eigene Texte; Engine-Texte: CooldownTime_Core/Locales); gepflegt mit go -C tools/locale run . -dir <abs>/PaladinTimeForever/Locales -file ... (make locale setzt -dir fest).
local _, ns = ...
if ns.INERT then return end
ns.locales.enUS = {
  OPTIONS_TAB_PALADINTIMEFOREVER = "%s",
  PTF_DISABLED_OTHER_CLASS = "This character is not a paladin: %s is turned off for it from the next load.",
  PTF_INTRO = "Ready-made set for paladins in WoW Forever: warns about a missing seal, aura or blessing and shows Vengeance, seal echoes, procs and cooldowns as icons and bars.",
  PTF_RULE_AURA = "Aura missing (Devotion, Retribution, ...)",
  PTF_RULE_BLESSING = "Blessing missing (Might, Wisdom, Kings)",
  PTF_RULE_BULWARK = "Templar's Bulwark",
  PTF_RULE_DIVINE_FAVOR = "Divine Favor",
  PTF_RULE_DIVINE_PROTECTION = "Divine Protection",
  PTF_RULE_DIVINE_SHIELD = "Divine Shield",
  PTF_RULE_ECHOES = "Unsealed Wrath: 3 seal echoes",
  PTF_RULE_HOLY_SHIELD = "Holy Shield",
  PTF_RULE_INFUSION = "Infusion of Light: faster Holy Light",
  PTF_RULE_RECKONING = "Reckoning: 4 extra attacks",
  PTF_RULE_REDOUBT = "Redoubt",
  PTF_RULE_RIGHTEOUS_FURY = "Righteous Fury missing (tanks)",
  PTF_RULE_SEAL = "Seal missing (in combat)",
  PTF_RULE_SYMBOL = "Symbols of Kings running low",
  PTF_RULE_VENGEANCE = "Vengeance: 5 stacks",
  PTF_SYMBOL_TIP = "Greater Blessings need a Symbol of Kings – %d left in your bags.",
}
