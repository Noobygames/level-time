-- Texte deDE von Shaman Time Forever (nur eigene Texte; Engine-Texte: CooldownTime_Core/Locales); gepflegt mit go -C tools/locale run . -dir <abs>/ShamanTimeForever/Locales -file ... (make locale setzt -dir fest).
local _, ns = ...
if ns.INERT then return end
ns.locales.deDE = {
  OPTIONS_TAB_SHAMANTIMEFOREVER = "%s",
  STF_RULE_BLOODLUST = "Kampfrausch / Heldentum",
  STF_RULE_CLEARCASTING = "Freizaubern aktiv",
  STF_RULE_ELEMENTAL_MASTERY = "Elementarbeherrschung",
  STF_RULE_IMBUE = "Waffen-Verzauberung fehlt (Windzorn, Flammenzunge, ...)",
  STF_RULE_MAELSTROM = "Waffe des Mahlstroms: 5 Ladungen",
  STF_RULE_NATURES_SWIFTNESS = "Schnelligkeit der Natur",
  STF_RULE_SHAMANISTIC_RAGE = "Schamanistische Wut",
  STF_RULE_SHIELD = "Schild fehlt (Blitzschlag, Wasser)",
  STF_ANKH_TIP = "Reinkarnation braucht ein Ankh – noch %d im Inventar.",
  STF_RULE_ANKH = "Ankh knapp",
  STF_INTRO = "Fertiges Set für Schamanen in WoW Forever: warnt vor fehlendem Schild und fehlender Waffenverzauberung und zeigt Procs, Mahlstrom-Ladungen sowie Abklingzeiten als Symbole und Leisten.",
  STF_DISABLED_OTHER_CLASS = "Dieser Charakter ist kein Schamane: %s ist für ihn ab dem nächsten Laden ausgeschaltet.",
}
