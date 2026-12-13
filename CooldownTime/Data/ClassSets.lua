-- Klassendaten von Cooldown Time: mitgelieferte Alarm-Regeln, Abklingzeit-Zauber, Aura-Leiste und Stapel-Auren als Sets
-- (Core/ClassSets.lua). Die Regel-Ids sind Schlüssel in den gespeicherten Einstellungen und dürfen sich nie ändern.
-- Form eines Sets: { class (nil = alle Klassen), rules, cooldowns = { Rang-Listen }, auraBar = { buffs, debuffs }, stackAuras }.
local _, ns = ...
if ns.INERT then return end

-- Alarm-Regeln (Form: Assist/AuraRules.lua)
-- requiresSpell: Regel nur, wenn der Spieler einen dieser Zauber kennt (Talente, Fraktionszauber, Erweiterung); sonst
-- gibt es sie weder im Editor noch als Alarm (Rules.Available)
-- ungeprüft (Spell-IDs): 408505 (Forever/Season of Discovery) und 53817 (Wrath) für Waffe des Mahlstroms, 16246/12536/
-- 16870 für Freizaubern (Schamane/Magier/Druide). Prüfung LT663.auras.alertSecrecy; gelernte Namen fangen Abweichungen auf.
local RULES = {
  -- Ruhige Voreinstellung: nur Mahlstrom und Freizaubern leuchten, nur Mahlstrom spielt einen Ton (soundOff); der Rest
  -- zeigt nur das Symbol. Leuchten und Ton bleiben in effects, damit der Editor sie anbieten kann.
  -- Blitzschlag-/Wasserschild fehlt (IDs wie CollapsedBuffs.SHIELD_IDS ohne Erdschild)
  -- shortcut: Erdschild (974) fehlt in der Liste, sein Ende soll nicht piepen; ein Wechsel Blitzschlag- auf Wasserschild
  --   piept deshalb einmal, bis es einen Ton je Aura-Gruppe gibt
  { id = "shamanShield", nameKey = "CT_RULE_SHIELD", class = "SHAMAN", condition = "missing",
    -- Blitzschlagschild Rang 1-7 (Classic), Wasserschild (Forever); 24398/52127 kennt Forever nicht. Ohne Erdschild (974):
    -- wird von anderen gewirkt
    spellIDs = { 324, 325, 905, 945, 8134, 10431, 10432, 408510 },
    effects = { icon = true, edge = true, sound = true }, color = { 0.3, 0.55, 1 },
    soundOff = true, defaults = { glow = "none" } },
  { id = "maelstrom", nameKey = "CT_RULE_MAELSTROM", class = "SHAMAN", condition = "stacks", stacks = 5,
    spellIDs = { 408505, 53817 },
    effects = { icon = true, glow = true, edge = true, sound = true }, color = { 1, 0.85, 0.2 } },
  { id = "clearcasting", nameKey = "CT_RULE_CLEARCASTING", condition = "present",
    spellIDs = { 16246, 12536, 16870 },
    effects = { icon = true, glow = true, edge = true, sound = true }, color = { 0.7, 0.35, 1 },
    soundOff = true },
  -- Waffen-Verzauberung der Haupthand fehlt (Felsbeißer, Windzorn, Flammenzunge, Frostbrand; Rang-IDs aus Classic Era,
  -- ungeprüft in Forever): kein Buff, gelesen über Assist/WeaponImbue.lua
  { id = "shamanImbue", nameKey = "CT_RULE_IMBUE", class = "SHAMAN", condition = "missing", imbue = true, requiresSpell = true,
    spellIDs = { 8017, 8018, 8019, 10399, 16314, 16315, 16316,  -- Felsbeißer
      8232, 8235, 10486, 16362,                                 -- Windzorn
      8024, 8027, 8030, 16339, 16341, 16342,                    -- Flammenzunge
      8033, 8038, 10456, 16355, 16356 },                        -- Frostbrand
    effects = { icon = true, sound = true }, color = { 1, 0.6, 0.2 }, soundOff = true },
  -- Schamanen-Fähigkeiten mit Wirkdauer: Symbol mit Restzeit, Ton aus (ungeprüfte Spell-IDs aus Classic Era/TBC;
  -- Namen der IDs fangen Abweichungen in Forever auf)
  { id = "elementalMastery", nameKey = "CT_RULE_ELEMENTAL_MASTERY", class = "SHAMAN", condition = "present",
    spellIDs = { 16166 }, effects = { icon = true, glow = true, sound = true }, color = { 0.3, 0.55, 1 },
    soundOff = true, requiresSpell = true, defaults = { text = "time", glow = "none" } },
  { id = "naturesSwiftness", nameKey = "CT_RULE_NATURES_SWIFTNESS", class = "SHAMAN", condition = "present",
    spellIDs = { 16188 }, effects = { icon = true, glow = true, sound = true }, color = { 0.3, 0.9, 0.4 },
    soundOff = true, requiresSpell = true, defaults = { text = "time", glow = "none" } },
  { id = "shamanisticRage", nameKey = "CT_RULE_SHAMANISTIC_RAGE", class = "SHAMAN", condition = "present",
    -- 425336: Zorn des Scharfsehers (Forever-Rune, gleiche Wirkung)
    spellIDs = { 30823, 425336 }, effects = { icon = true, glow = true, sound = true }, color = { 1, 0.85, 0.2 },
    soundOff = true, requiresSpell = true, defaults = { text = "time", glow = "none" } },
  { id = "bloodlust", nameKey = "CT_RULE_BLOODLUST", class = "SHAMAN", condition = "present",
    spellIDs = { 2825, 32182 }, effects = { icon = true, glow = true, sound = true }, color = { 1, 0.3, 0.3 },
    soundOff = true, requiresSpell = true, defaults = { text = "time", glow = "none" } },
}

-- Abklingzeit-Zauber je Klasse (Form: Assist/CooldownSpells.lua)
local COOLDOWNS = {
  WARRIOR = { { 100, 6178, 11578 }, { 2687 }, { 355 }, { 871 }, { 6552, 6554 } },
  PALADIN = { { 853, 5588, 5589, 10308 }, { 642, 1020 }, { 633, 2800, 10310 }, { 498, 5573 } },
  HUNTER = { { 5384 }, { 3045 }, { 1499, 14310, 14311 }, { 781, 14272, 14273 }, { 5116 } },
  ROGUE = { { 5277 }, { 2983, 8696, 11305 }, { 1766, 1767, 1768, 1769 }, { 1856, 1857 }, { 2094 } },
  PRIEST = { { 8122, 8124, 10888, 10890 }, { 586, 9578, 9579, 9592, 10941, 10942 }, { 14751 } },
  SHAMAN = { { 8042, 8044, 8045, 8046, 10412, 10413, 10414 }, { 8056, 8058, 10472, 10473 },
    { 1535, 8498, 8499, 11314, 11315 }, { 8050, 8052, 8053, 10447, 10448, 29228 },
    -- Sturmschlag, Elementarbeherrschung, Schnelligkeit der Natur, Schamanistische Wut, Kampfrausch, Heldentum (ungeprüft);
    -- Schamanistische Wut mit Zorn des Scharfsehers (Forever, 425336); Totem der Manaflut Rang 1-3 (Wiederherstellung)
    { 17364, optional = true }, { 16166, optional = true }, { 16188, optional = true },
    { 30823, 425336, optional = true }, { 2825, optional = true }, { 32182, optional = true },
    { 16190, 17354, 17359, optional = true } },
  MAGE = { { 1953 }, { 122, 865, 6131, 10230 }, { 2139 }, { 2136, 2137, 2138, 8412, 8413, 10197, 10199 }, { 12051 } },
  WARLOCK = { { 6789, 17925, 17926 }, { 5484, 17928 }, { 18708 } },
  DRUID = { { 22812 }, { 29166 }, { 20484, 20739, 20742, 20747, 20748 }, { 5211, 6798, 8983 }, { 6795 } },
}

-- Aura-Leiste je Klasse (Form: Assist/AuraBar.lua)
-- Je Klasse: buffs = eigene Buffs mit Dauer, debuffs = eigene DoTs auf dem Ziel; ein Eintrag ist die Liste der Rang-IDs
local AURA_BAR = {
  WARRIOR = { buffs = { { 6673, 5242, 6192, 11549, 11550, 11551, 25289 } },
    debuffs = { { 772, 6546, 6547, 6548, 11572, 11573, 11574 }, { 7386, 7405, 8380, 11596, 11597 } } },
  HUNTER = { buffs = { { 13165, 14318, 14319, 14320, 14321, 14322 } },
    debuffs = { { 1978, 13549, 13550, 13551, 13552, 13553, 13554 }, { 1130, 14323, 14324, 14325 } } },
  ROGUE = { buffs = { { 5171, 6774 } }, debuffs = { { 1943, 8639, 8640, 11273, 11274, 11275 } } },
  PRIEST = { buffs = { { 588, 7128, 602, 1006, 10951, 10952 } },
    debuffs = { { 589, 594, 970, 992, 2767, 10892, 10893, 10894 } } },
  SHAMAN = { buffs = { { 324, 325, 905, 945, 8134, 10431, 10432 }, { 408510 } }, debuffs = { { 8050, 8052, 8053, 10447, 10448, 29228 } } },
  MAGE = { buffs = { { 168, 7300, 7301, 7302, 7320, 10219, 10220 } }, debuffs = {} },
  WARLOCK = { buffs = { { 687, 696, 706 } },
    debuffs = { { 172, 6222, 6223, 7648, 11671, 11672, 25311 }, { 980, 1014, 6217, 11711, 11712, 11713 },
      { 348, 707, 1094, 2941, 11665, 11667, 11668, 25309 } } },
  DRUID = { buffs = { { 1126, 5232, 6756, 5234, 8907, 9884, 9885 } },
    debuffs = { { 8921, 8924, 8925, 8926, 8927, 8928, 8929, 9833, 9834, 9835 } } },
  PALADIN = { buffs = { { 21084 } }, debuffs = {} },
}

-- Stapel-Auren (Form: Assist/StackAuras.lua)
-- Mitgelieferte Auren: ruleId aus AuraRules (Spell-IDs samt gelernter), maxStacks (höchstens 5: so viele Stufen haben
-- die Bilder), theme aus AuraSprites.THEMES, style 1..AuraSprites.STYLES, layout aus AuraSprites.SHAPES
local STACK_AURAS = {
  { ruleId = "maelstrom", maxStacks = 5, theme = "Lightning", style = 1, layout = "Ring" },
}

-- Ein Set je Klasse; Regeln ohne Klasse bilden ein Set für alle Klassen. Stapel-Auren gehören zur Klasse ihrer Regel.
local CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
local sets, general = {}, { rules = {} }
for _, class in ipairs(CLASSES) do
  sets[class] = { class = class, rules = {}, cooldowns = COOLDOWNS[class], auraBar = AURA_BAR[class], stackAuras = {} }
end
for _, rule in ipairs(RULES) do
  local list = (rule.class and sets[rule.class] or general).rules
  list[#list + 1] = rule
end
for _, def in ipairs(STACK_AURAS) do
  for _, rule in ipairs(RULES) do
    if rule.id == def.ruleId then (rule.class and sets[rule.class] or general).stackAuras = { def } end
  end
end
for _, class in ipairs(CLASSES) do ns.ClassSets.Register(sets[class]) end
ns.ClassSets.Register(general)
