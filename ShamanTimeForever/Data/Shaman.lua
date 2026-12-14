-- Schamanen-Set von Shaman Time Forever (Form: CooldownTime/Data/ClassSets.lua, Engine: CooldownTime_Core/Core/ClassSets.lua).
-- Kopie der Schamanen-Daten von Cooldown Time (die behalten sie für Spieler ohne dieses Addon); nur dort schon vorhandene
-- Spell-IDs, keine neuen (Ausnahme: 403 Blitzschlag Rang 1 als Leuchten auf der Aktionsleiste, LT-754).
-- Die Regel-Ids sind Schlüssel in ShamanTimeForeverDB und dürfen sich nie ändern.
-- ungeprüft (Spell-IDs): 408505 (Forever/Season of Discovery) für Waffe des Mahlstroms, 16246 für Freizaubern;
-- gelernte Namen fangen Abweichungen auf (Prüfung LT663.auras.alertSecrecy).
local _, ns = ...
if ns.INERT then return end

local RULES = {
  -- Ruhige Voreinstellung: nur Mahlstrom und Freizaubern leuchten, nur Mahlstrom spielt einen Ton (soundOff); der Rest
  -- zeigt nur das Symbol. Leuchten und Ton bleiben in effects, damit der Editor sie anbieten kann.
  { id = "shamanShield", nameKey = "STF_RULE_SHIELD", class = "SHAMAN", condition = "missing",
    -- Blitzschlagschild Rang 1-7 (Classic), Wasserschild (Forever); 24398/52127 kennt Forever nicht. Ohne Erdschild (974):
    -- wird von anderen gewirkt
    spellIDs = { 324, 325, 905, 945, 8134, 10431, 10432, 408510 },
    effects = { icon = true, edge = true, sound = true }, color = { 0.3, 0.55, 1 },
    soundOff = true, defaults = { glow = "none" } },
  { id = "maelstrom", nameKey = "STF_RULE_MAELSTROM", class = "SHAMAN", condition = "stacks", stacks = 5,
    spellIDs = { 408505, 53817 }, defaults = { glowSpell = 403 },  -- Blitzschlag leuchtet (alle Ränge über den Namen)
    effects = { icon = true, glow = true, edge = true, sound = true }, color = { 1, 0.85, 0.2 } },
  { id = "clearcasting", nameKey = "STF_RULE_CLEARCASTING", class = "SHAMAN", condition = "present",
    -- Feuernova leuchtet: in Forever die Rune 408345 (Spieler im Spiel bestätigt 2026-12-13, Symbol 135824); die Classic-
    -- Totem-ID 1535 kennt Forever nicht (Debug-Check LT754.glow.findButtons: Name nil)
    spellIDs = { 16246 }, defaults = { glowSpell = 408345 },
    effects = { icon = true, glow = true, edge = true, sound = true }, color = { 0.7, 0.35, 1 },
    soundOff = true },
  -- Waffen-Verzauberung der Haupthand fehlt (Felsbeißer, Windzorn, Flammenzunge, Frostbrand; Rang-IDs aus Classic Era,
  -- ungeprüft in Forever): kein Buff, gelesen über Assist/WeaponImbue.lua
  { id = "shamanImbue", nameKey = "STF_RULE_IMBUE", class = "SHAMAN", condition = "missing", imbue = true, requiresSpell = true,
    spellIDs = { 8017, 8018, 8019, 10399, 16314, 16315, 16316,  -- Felsbeißer
      8232, 8235, 10486, 16362,                                 -- Windzorn
      8024, 8027, 8030, 16339, 16341, 16342,                    -- Flammenzunge
      8033, 8038, 10456, 16355, 16356 },                        -- Frostbrand
    effects = { icon = true, sound = true }, color = { 1, 0.6, 0.2 }, soundOff = true },
  -- Schamanen-Fähigkeiten mit Wirkdauer: Symbol mit Restzeit, Ton aus (ungeprüfte Spell-IDs aus Classic Era/TBC;
  -- Namen der IDs fangen Abweichungen in Forever auf)
  { id = "elementalMastery", nameKey = "STF_RULE_ELEMENTAL_MASTERY", class = "SHAMAN", condition = "present",
    spellIDs = { 16166 }, effects = { icon = true, glow = true, sound = true }, color = { 0.3, 0.55, 1 },
    soundOff = true, requiresSpell = true, defaults = { text = "time", glow = "none" } },
  { id = "naturesSwiftness", nameKey = "STF_RULE_NATURES_SWIFTNESS", class = "SHAMAN", condition = "present",
    spellIDs = { 16188 }, effects = { icon = true, glow = true, sound = true }, color = { 0.3, 0.9, 0.4 },
    soundOff = true, requiresSpell = true, defaults = { text = "time", glow = "none" } },
  { id = "shamanisticRage", nameKey = "STF_RULE_SHAMANISTIC_RAGE", class = "SHAMAN", condition = "present",
    -- 425336: Zorn des Scharfsehers (Forever-Rune, gleiche Wirkung)
    spellIDs = { 30823, 425336 }, effects = { icon = true, glow = true, sound = true }, color = { 1, 0.85, 0.2 },
    soundOff = true, requiresSpell = true, defaults = { text = "time", glow = "none" } },
  -- Kampfrausch/Heldentum (TBC-IDs, ungeprüft in Forever): kennt der Client keine, nimmt das Symbol die feste Datei
  -- (icon), statt eines Fragezeichens (Prüfung LT756.ct.icons)
  { id = "bloodlust", nameKey = "STF_RULE_BLOODLUST", class = "SHAMAN", condition = "present",
    spellIDs = { 2825, 32182 }, icon = "Interface\\Icons\\Spell_Nature_BloodLust",
    effects = { icon = true, glow = true, sound = true }, color = { 1, 0.3, 0.3 },
    soundOff = true, requiresSpell = true, defaults = { text = "time", glow = "none" } },
  -- Ankh (17030) für Reinkarnation (20608) knapp: höchstens count Stück in den Taschen, Zahl im Symbol. Gibt es nur mit
  -- gelernter Reinkarnation. Level Times Reagenzien-Hinweis schweigt dann zum Ankh (CooldownTimeCore.CoversItem).
  { id = "ankh", nameKey = "STF_RULE_ANKH", tipKey = "STF_ANKH_TIP", class = "SHAMAN", condition = "item",
    itemID = 17030, count = 2, spellIDs = { 20608 }, requiresSpell = true, icon = 133439,
    effects = { icon = true }, color = { 1, 0.85, 0.2 } },
}

-- Abklingzeit-Zauber (Rang-Listen; Schocks als ein Symbol über db.cdGroups der Engine, Schmuck über db.cdTrinkets, Standard an)
local COOLDOWNS = {
  { 8042, 8044, 8045, 8046, 10412, 10413, 10414 }, { 8056, 8058, 10472, 10473 },
  -- Feuernova: Classic-Ränge (Schlüssel 1535 bleibt), Forever-Rune 408345
  { 1535, 8498, 8499, 11314, 11315, 408345 }, { 8050, 8052, 8053, 10447, 10448, 29228 },
  -- Sturmschlag, Elementarbeherrschung, Schnelligkeit der Natur, Schamanistische Wut, Kampfrausch, Heldentum (ungeprüft);
  -- Schamanistische Wut mit Zorn des Scharfsehers (Forever, 425336); Totem der Manaflut Rang 1-3 (Wiederherstellung)
  { 17364, optional = true }, { 16166, optional = true }, { 16188, optional = true },
  { 30823, 425336, optional = true }, { 2825, optional = true }, { 32182, optional = true },
  { 16190, 17354, 17359, optional = true },
}

-- Aura-Leiste: eigene Schilde und Erdschock
local AURA_BAR = {
  buffs = { { 324, 325, 905, 945, 8134, 10431, 10432 }, { 408510 } },
  debuffs = { { 8050, 8052, 8053, 10447, 10448, 29228 } },
}

-- Stapel-Aura: Waffe des Mahlstroms (Regel maelstrom)
local STACK_AURAS = { { ruleId = "maelstrom", maxStacks = 5, theme = "Lightning", style = 1, layout = "Ring" } }

ns.ClassSets.Register({ class = "SHAMAN", rules = RULES, cooldowns = COOLDOWNS, auraBar = AURA_BAR, stackAuras = STACK_AURAS })
