-- Texte esES von Paladin Time Forever (nur eigene Texte; Engine-Texte: CooldownTime_Core/Locales); gepflegt mit go -C tools/locale run . -dir <abs>/PaladinTimeForever/Locales -file ... (make locale setzt -dir fest).
local _, ns = ...
if ns.INERT then return end
ns.locales.esES = {
  OPTIONS_TAB_PALADINTIMEFOREVER = "%s",
  PTF_DISABLED_OTHER_CLASS = "Este personaje no es paladín: %s queda desactivado para él a partir de la próxima carga.",
  PTF_INTRO = "Conjunto listo para paladines en WoW Forever: avisa si falta el sello, el aura o la bendición y muestra Venganza, los ecos de sello, los procs y las reutilizaciones como iconos y barras.",
  PTF_RULE_AURA = "Falta el aura (Devoción, Reprensión, ...)",
  PTF_RULE_BLESSING = "Falta la bendición (Poderío, Sabiduría, Reyes)",
  PTF_RULE_BULWARK = "Baluarte de templario",
  PTF_RULE_DIVINE_FAVOR = "Favor divino",
  PTF_RULE_DIVINE_PROTECTION = "Protección divina",
  PTF_RULE_DIVINE_SHIELD = "Escudo divino",
  PTF_RULE_ECHOES = "Cólera desellada: 3 ecos de sello",
  PTF_RULE_HOLY_SHIELD = "Escudo Sagrado",
  PTF_RULE_INFUSION = "Infusión de Luz: Luz Sagrada más rápida",
  PTF_RULE_RECKONING = "Expiación: 4 ataques adicionales",
  PTF_RULE_REDOUBT = "Baluarte",
  PTF_RULE_RIGHTEOUS_FURY = "Falta Furia justa (tanques)",
  PTF_RULE_SEAL = "Falta el sello (en combate)",
  PTF_RULE_SYMBOL = "Quedan pocos Símbolos de reyes",
  PTF_RULE_VENGEANCE = "Venganza: 5 acumulaciones",
  PTF_SYMBOL_TIP = "Las bendiciones superiores necesitan un Símbolo de reyes: quedan %d en tus bolsas.",
}
