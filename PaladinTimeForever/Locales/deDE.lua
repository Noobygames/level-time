-- Texte deDE von Paladin Time Forever (nur eigene Texte; Engine-Texte: CooldownTime_Core/Locales); gepflegt mit go -C tools/locale run . -dir <abs>/PaladinTimeForever/Locales -file ... (make locale setzt -dir fest).
local _, ns = ...
if ns.INERT then return end
ns.locales.deDE = {
  OPTIONS_TAB_PALADINTIMEFOREVER = "%s",
  PTF_DISABLED_OTHER_CLASS = "Dieser Charakter ist kein Paladin: %s ist für ihn ab dem nächsten Laden ausgeschaltet.",
  PTF_INTRO = "Fertiges Set für Paladine in WoW Forever: warnt vor fehlendem Siegel, fehlender Aura und fehlendem Segen und zeigt Rache, Siegel-Echos, Procs sowie Abklingzeiten als Symbole und Leisten.",
  PTF_RULE_AURA = "Aura fehlt (Hingabe, Vergeltung, ...)",
  PTF_RULE_BLESSING = "Segen fehlt (Macht, Weisheit, Könige)",
  PTF_RULE_BULWARK = "Bollwerk des Templers",
  PTF_RULE_DIVINE_FAVOR = "Göttliche Gunst",
  PTF_RULE_DIVINE_PROTECTION = "Göttlicher Schutz",
  PTF_RULE_DIVINE_SHIELD = "Gottesschild",
  PTF_RULE_ECHOES = "Entfesselter Zorn: 3 Siegel-Echos",
  PTF_RULE_HOLY_SHIELD = "Heiliger Schild",
  PTF_RULE_INFUSION = "Lichtinfusion: schnelles Heiliges Licht",
  PTF_RULE_RECKONING = "Abrechnung: 4 Extra-Angriffe",
  PTF_RULE_REDOUBT = "Verschanzen",
  PTF_RULE_RIGHTEOUS_FURY = "Zorn der Gerechtigkeit fehlt (Tanks)",
  PTF_RULE_SEAL = "Siegel fehlt (im Kampf)",
  PTF_RULE_SYMBOL = "Symbol der Könige knapp",
  PTF_RULE_VENGEANCE = "Rache: 5 Stapel",
  PTF_SYMBOL_TIP = "Große Segen brauchen ein Symbol der Könige – noch %d im Inventar.",
}
