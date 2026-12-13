-- Texte esES von Cooldown Time (nur eigene Texte; Engine-Texte: CooldownTime_Core/Locales); gepflegt mit make locale ARGS="-dir CooldownTime/Locales -file ...".
local _, ns = ...
if ns.INERT then return end
ns.locales.esES = {
  CT_RULE_CLEARCASTING = "Premonición activa",
  CT_RULE_MAELSTROM = "Arma Vorágine: 5 cargas",
  CT_RULE_SHIELD = "Falta el escudo (Rayos, Agua, Tierra)",
  OPTIONS_TAB_COOLDOWNTIME = "%s",
  CT_RULE_BLOODLUST = "Ansia de sangre / Heroísmo",
  CT_RULE_ELEMENTAL_MASTERY = "Maestría elemental",
  CT_RULE_IMBUE = "Falta imbuimiento de arma (Furia del viento, Lengua de fuego, ...)",
  CT_RULE_NATURES_SWIFTNESS = "Presteza de la naturaleza",
  CT_RULE_SHAMANISTIC_RAGE = "Ira chamánica",
  CT_CLASS_CLAIMED = "Tu clase la gestiona %s, Cooldown Time no muestra nada aquí.",
}
