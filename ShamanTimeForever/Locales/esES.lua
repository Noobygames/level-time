-- Texte esES von Shaman Time Forever (nur eigene Texte; Engine-Texte: CooldownTime_Core/Locales); gepflegt mit go -C tools/locale run . -dir <abs>/ShamanTimeForever/Locales -file ... (make locale setzt -dir fest).
local _, ns = ...
if ns.INERT then return end
ns.locales.esES = {
  OPTIONS_TAB_SHAMANTIMEFOREVER = "%s",
  STF_RULE_BLOODLUST = "Ansia de sangre / Heroísmo",
  STF_RULE_CLEARCASTING = "Premonición activa",
  STF_RULE_ELEMENTAL_MASTERY = "Maestría elemental",
  STF_RULE_IMBUE = "Falta imbuimiento de arma (Furia del viento, Lengua de fuego, ...)",
  STF_RULE_MAELSTROM = "Arma Vorágine: 5 cargas",
  STF_RULE_NATURES_SWIFTNESS = "Presteza de la naturaleza",
  STF_RULE_SHAMANISTIC_RAGE = "Ira chamánica",
  STF_RULE_SHIELD = "Falta el escudo (Rayos, Agua)",
  STF_ANKH_TIP = "Reencarnación necesita un Anj: quedan %d en tus bolsas.",
  STF_RULE_ANKH = "Quedan pocos Anj",
  STF_INTRO = "Conjunto listo para chamanes en WoW Forever: avisa si falta el escudo o el imbuimiento de arma y muestra procs, cargas de Vorágine y reutilizaciones como iconos y barras.",
  STF_DISABLED_OTHER_CLASS = "Este personaje no es chamán: %s queda desactivado para él desde la próxima carga.",
}
