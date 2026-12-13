-- Texte deDE von Cooldown Time (nur eigene Texte; Engine-Texte: CooldownTime_Core/Locales); gepflegt mit make locale ARGS="-dir CooldownTime/Locales -file ...".
local _, ns = ...
if ns.INERT then return end
ns.locales.deDE = {
  CT_RULE_CLEARCASTING = "Freizaubern aktiv",
  CT_RULE_MAELSTROM = "Waffe des Mahlstroms: 5 Ladungen",
  CT_RULE_SHIELD = "Schild fehlt (Blitzschlag, Wasser, Erde)",
  OPTIONS_TAB_COOLDOWNTIME = "%s",
  CT_RULE_BLOODLUST = "Kampfrausch / Heldentum",
  CT_RULE_ELEMENTAL_MASTERY = "Elementarbeherrschung",
  CT_RULE_IMBUE = "Waffen-Verzauberung fehlt (Windzorn, Flammenzunge, ...)",
  CT_RULE_NATURES_SWIFTNESS = "Schnelligkeit der Natur",
  CT_RULE_SHAMANISTIC_RAGE = "Schamanistische Wut",
  CT_CLASS_CLAIMED = "Deine Klasse wird von %s angezeigt, Cooldown Time zeigt hier nichts.",
}
