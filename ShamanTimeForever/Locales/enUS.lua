-- Texte enUS von Shaman Time Forever (nur eigene Texte; Engine-Texte: CooldownTime_Core/Locales); gepflegt mit go -C tools/locale run . -dir <abs>/ShamanTimeForever/Locales -file ... (make locale setzt -dir fest).
local _, ns = ...
if ns.INERT then return end
ns.locales.enUS = {
  OPTIONS_TAB_SHAMANTIMEFOREVER = "%s",
  STF_RULE_BLOODLUST = "Bloodlust / Heroism",
  STF_RULE_CLEARCASTING = "Clearcasting active",
  STF_RULE_ELEMENTAL_MASTERY = "Elemental Mastery",
  STF_RULE_IMBUE = "Weapon imbue missing (Windfury, Flametongue, ...)",
  STF_RULE_MAELSTROM = "Maelstrom Weapon: 5 stacks",
  STF_RULE_NATURES_SWIFTNESS = "Nature's Swiftness",
  STF_RULE_SHAMANISTIC_RAGE = "Shamanistic Rage",
  STF_RULE_SHIELD = "Shield missing (Lightning, Water)",
  STF_ANKH_TIP = "Reincarnation needs an Ankh – %d left in your bags.",
  STF_RULE_ANKH = "Ankh low",
  STF_INTRO = "Ready-made set for shamans in WoW Forever: warns about a missing shield or weapon imbue and shows procs, Maelstrom stacks and cooldowns as icons and bars.",
  STF_DISABLED_OTHER_CLASS = "This character is not a shaman: %s is turned off for it from the next load.",
}
