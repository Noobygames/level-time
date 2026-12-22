-- Paladin-Set von Paladin Time Forever (Form: CooldownTime/Data/ClassSets.lua, Engine: CooldownTime_Core/Core/ClassSets.lua).
-- Spell-IDs, Dauer, Stapel und Abklingzeit aus den Spieldaten von WoW Forever (DB2 über wago.tools, Build 1.60.1.71542),
-- welche Fähigkeiten die Klasse hat: talentsforever.com (LT-829). Im Spiel ungeprüft (Prüfungen LT829.paladin.*).
-- Forever: Richturteil verbraucht das Siegel nicht (es läuft nach 30 s aus); Segen des Lichts, der Rettung und des
-- Refugiums und die Aura der Heiligkeit gibt es nicht.
-- Die Regel-Ids sind Schlüssel in PaladinTimeForeverDB und dürfen sich nie ändern.
local _, ns = ...
if ns.INERT then return end

local GOLD, BLUE, RED, WHITE = { 1, 0.85, 0.2 }, { 0.3, 0.55, 1 }, { 1, 0.3, 0.3 }, { 1, 1, 1 }
local HOLY_LIGHT = 635  -- Rang 1; auf der Aktionsleiste leuchten alle Ränge (über den Namen)

local SEALS = {
  20154, 21084, 20287, 20288, 20289, 20290, 20291, 20292, 20293,  -- Rechtschaffenheit
  21082, 20162, 20305, 20306, 20307, 20308,                       -- Kreuzfahrer
  1311649, 1311656, 20163, 20419, 20421, 20422, 20423,            -- Furor (Forever)
  20375, 20915, 20918, 20919, 20920,                              -- Befehl
  20164,                                                          -- Gerechtigkeit
  20165, 20347, 20348, 20349,                                     -- Licht
  20166, 20356, 20357,                                            -- Weisheit
}

-- Fähigkeit oder Proc mit Wirkdauer: Symbol mit Restzeit, ohne Leuchten und Ton (beides im Editor wählbar)
local function timed(id, nameKey, spellIDs, color, requiresSpell)
  return { id = id, nameKey = nameKey, class = "PALADIN", condition = "present", spellIDs = spellIDs,
    requiresSpell = requiresSpell, effects = { icon = true, glow = true, sound = true }, color = color,
    soundOff = true, defaults = { text = "time", glow = "none" } }
end

local RULES = {
  -- Ruhige Voreinstellung: es leuchten nur volle Rache, volle Echos, Göttliche Gunst und Lichtinfusion, nur volle Rache
  -- spielt einen Ton (soundOff); der Rest zeigt nur das Symbol
  -- ein Siegel hält 30 s: außerhalb des Kampfs stünde die Warnung dauernd da
  { id = "seal", nameKey = "PTF_RULE_SEAL", class = "PALADIN", condition = "missing", spellIDs = SEALS, combatOnly = true,
    effects = { icon = true, edge = true, sound = true }, color = GOLD, soundOff = true, defaults = { glow = "none" } },
  { id = "paladinAura", nameKey = "PTF_RULE_AURA", class = "PALADIN", condition = "missing",
    spellIDs = { 465, 10290, 643, 10291, 1032, 10292, 10293,  -- Hingabe
      7294, 10298, 10299, 10300, 10301,                       -- Vergeltung
      19746,                                                  -- Konzentration
      19876, 19895, 19896, 19888, 19897, 19898, 19891, 19899, 19900 },  -- Schatten-, Frost-, Feuerwiderstand
    effects = { icon = true, edge = true, sound = true }, color = BLUE, soundOff = true, defaults = { glow = "none" } },
  { id = "blessing", nameKey = "PTF_RULE_BLESSING", class = "PALADIN", condition = "missing",
    spellIDs = { 19740, 19834, 19835, 19836, 19837, 19838, 25291, 25782, 25916,  -- Macht
      19742, 19850, 19852, 19853, 19854, 25290, 25894, 25918,                    -- Weisheit
      20217, 25898 },                                                            -- Könige
    effects = { icon = true, edge = true, sound = true }, color = WHITE, soundOff = true, defaults = { glow = "none" } },
  -- braucht nur, wer tankt
  { id = "righteousFury", nameKey = "PTF_RULE_RIGHTEOUS_FURY", class = "PALADIN", condition = "missing", requiresSpell = true,
    startsOff = true,
    spellIDs = { 25780 }, effects = { icon = true, edge = true, sound = true }, color = RED, soundOff = true,
    defaults = { glow = "none" } },
  { id = "vengeance", nameKey = "PTF_RULE_VENGEANCE", class = "PALADIN", condition = "stacks", stacks = 5,
    spellIDs = { 20050 }, effects = { icon = true, glow = true, edge = true, sound = true }, color = GOLD },
  -- Entfesselter Zorn (1310735): je gespeichertem Siegel ein eigener Buff
  { id = "sealEchoes", nameKey = "PTF_RULE_ECHOES", class = "PALADIN", condition = "stacks", stacks = 3,
    spellIDs = { 1311704, 1311703, 1311701, 1311705, 1328198, 1328206 },
    effects = { icon = true, glow = true, edge = true, sound = true }, color = WHITE, soundOff = true },
  -- Abrechnung: gespeicherte Extra-Angriffe
  { id = "reckoning", nameKey = "PTF_RULE_RECKONING", class = "PALADIN", condition = "stacks", stacks = 4,
    spellIDs = { 1326084 }, effects = { icon = true, glow = true, edge = true, sound = true }, color = RED,
    soundOff = true, defaults = { glow = "none" } },
  { id = "divineFavor", nameKey = "PTF_RULE_DIVINE_FAVOR", class = "PALADIN", condition = "present", requiresSpell = true,
    spellIDs = { 20216 }, effects = { icon = true, glow = true, edge = true, sound = true }, color = GOLD,
    soundOff = true, defaults = { glowSpell = HOLY_LIGHT } },
  { id = "infusionOfLight", nameKey = "PTF_RULE_INFUSION", class = "PALADIN", condition = "present",
    spellIDs = { 437063 }, effects = { icon = true, glow = true, edge = true, sound = true }, color = WHITE,
    soundOff = true, defaults = { text = "time", glowSpell = HOLY_LIGHT } },
  timed("holyShield", "PTF_RULE_HOLY_SHIELD", { 20925, 20927, 20928, 1239570 }, GOLD, true),
  timed("redoubt", "PTF_RULE_REDOUBT", { 20128 }, BLUE),
  timed("templarsBulwark", "PTF_RULE_BULWARK", { 1311015 }, GOLD, true),
  timed("divineShield", "PTF_RULE_DIVINE_SHIELD", { 642, 1020 }, GOLD, true),
  timed("divineProtection", "PTF_RULE_DIVINE_PROTECTION", { 498, 5573 }, BLUE, true),
  -- Symbol der Könige (21177) für die großen Segen; Level Times Reagenzien-Hinweis schweigt dann (CooldownTimeCore.CoversItem)
  { id = "symbolOfKings", nameKey = "PTF_RULE_SYMBOL", tipKey = "PTF_SYMBOL_TIP", class = "PALADIN", condition = "item",
    itemID = 21177, count = 5, spellIDs = { 25782, 25916, 25894, 25918, 25898 }, requiresSpell = true, icon = 134471,
    effects = { icon = true }, color = GOLD },
}

-- Abklingzeit-Zauber (Rang-Listen; optional = Talent oder nur in den Spieldaten: erscheint erst, wenn der Spieler ihn kennt)
local COOLDOWNS = {
  { 20271 },                                                                  -- Richturteil
  { 1310994, optional = true },                                               -- Schnelles Richturteil
  { 679, 678, 1866, 680, 2495, 5569, 10332, 10333 },                          -- Heiliger Stoß
  { 1311606, 20473, 20929, 20930, optional = true },                          -- Heiliger Schock
  { 1310911, 1311590, 1311595, optional = true },                             -- Light's Vigil
  { 20925, 20927, 20928, 1239570, optional = true },                          -- Heiliger Schild
  { 26573, 20116, 20922, 20923, 20924 },                                      -- Weihe
  { 879, 5614, 5615, 10312, 10313, 10314 },                                   -- Exorzismus
  { 24275, 24274, 24239 },                                                    -- Hammer des Zorns
  { 853, 5588, 5589, 10308 },                                                 -- Hammer der Gerechtigkeit
  { 2812, 10318 },                                                            -- Heiliger Zorn
  { 20066, optional = true }, { 20216, optional = true },                     -- Buße, Göttliche Gunst
  { 1311015, optional = true }, { 498, 5573 }, { 642, 1020 },                 -- Bollwerk, Göttlicher Schutz, Gottesschild
  { 1022, 5599, 10278 }, { 633, 2800, 10310 },                                -- Segen des Schutzes, Handauflegung
  { 407632, optional = true }, { 407778, optional = true }, { 407788, optional = true },
}

-- Aura-Leiste: laufendes Siegel (nur eines zugleich) und eigene Richturteile am Ziel. Die Siegel stehen dort mit in der
-- Liste, weil die Engine nur Einträge mit gelerntem Zauber zeigt und die Richturteil-Debuffs nie im Zauberbuch stehen
local AURA_BAR = {
  buffs = { SEALS },
  debuffs = {
    { 20185, 20344, 20345, 20346, 20165, 20347, 20348, 20349 },                                -- Licht
    { 20186, 20354, 20355, 20166, 20356, 20357 },                                              -- Weisheit
    { 21183, 20188, 20300, 20301, 20302, 20303, 21082, 20162, 20305, 20306, 20307, 20308 },    -- Kreuzfahrer
    { 20184, 20164 },                                                                          -- Gerechtigkeit
  },
}

-- Eigene Form je Stapel-Aura: Rache und Echos können zugleich laufen und liegen um denselben Anker
local STACK_AURAS = {
  { ruleId = "vengeance", maxStacks = 5, theme = "Holy", style = 1, layout = "Ring" },
  { ruleId = "sealEchoes", maxStacks = 3, theme = "Holy", style = 1, layout = "Sides" },
  { ruleId = "reckoning", maxStacks = 4, theme = "Holy", style = 1, layout = "Top" },
}

ns.ClassSets.Register({ class = "PALADIN", rules = RULES, cooldowns = COOLDOWNS, auraBar = AURA_BAR, stackAuras = STACK_AURAS })
