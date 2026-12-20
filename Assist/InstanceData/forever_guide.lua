-- Forever-Dungeonführer (von Hand gepflegt, nicht generiert; Stand 2026-11-13): was die Spieldaten von WoW Forever
-- nicht liefern. Schlüssel ist die Karten-ID der Instanz (wie ns.InstanceData); Flügel einer Karte (Kloster, Düsterbruch,
-- Stratholme, Schwarzfelsspitze) sind zusammengefasst.
-- ns.InstanceGuide = {
--   levels     = { [Karten-ID] = { MinLevel, MaxLevel } }   (Tabelle "Dungeon Levels" der Wowhead-Forever-Übersicht,
--                Stand 2026-11-14; je Karte die weiteste Spanne aller Flügel),
--   entrances  = { [Karten-ID] = { { uiMapID, x, y[, Flügel] }, ... } }  (x, y 0-1 auf der Zonenkarte; Flügel = Index in
--                wings, wenn dieser Eingang nur in einen Flügel führt: Hinweis beim Betreten, History/InstanceWings.lua),
--   bossLevels = { [encounterID] = Level },
--   rareBosses = { [encounterID] = true }   optionale Rar-Bosse der Bosslisten (nicht nötig für "abgeschlossen"),
--   rareSpawns = { [encounterID] = true }   davon echte Rare mit Spawn-Chance (Wowhead-Forever-Journal "(Rare)"):
--                im Tracker erst nach dem Kill,
--   wings      = { [Karten-ID] = { { encounterID, ... }, ... } }   Flügel einer Karte, letzter Boss = Endboss des Flügels,
--   encounterAliases = { [encounterID] = encounterID }   weitere IDs desselben Bosses -> eine gemeinsame ID der Gruppe,
--   bossNames  = { [encounterID] = Name (enUS) }   Namen, die in ns.BossData fehlen,
--   rareNpcs   = { [Karten-ID] = { [NPC-ID] = Name (enUS, nur Rückfall) } }   Rare ohne Encounter (Erkennung per Kampflog),
--   bossOrder  = { [Karten-ID] = { encounterID, ... } }   übliche Laufreihenfolge statt OrderIndex der Spieldaten,
--   endBosses  = { [encounterID] = true }   Endboss, wenn er nicht der letzte der Bossliste ist,
--   anyOrderMaps = { [Karten-ID] = true }   kein fester Endboss: der zuletzt fallende Pflichtboss schließt ab,
-- }
-- wings, encounterAliases, bossNames, rareNpcs und die Rar-Bosse außer 3511 wurden am 2026-11-14 einmalig importiert
-- (WTFPL-Quelle), siehe sources.md. Dungeonquests stehen in ns.DungeonDB (dungeon_db.lua).
-- Lesen: Tracking/InstanceInfo.lua (Level), History/InstanceBosses.lua (Boss-Level, Rar-Bosse, Aliase, Namen, Rare),
-- Assist/DungeonEntrances.lua (Eingänge).
local _, ns = ...
if ns.Client.Flavor() ~= "forever" then return end

ns.InstanceGuide = {
  levels = {
    [33] = { 22, 30 },
    [34] = { 22, 30 },
    [36] = { 18, 23 },
    [43] = { 15, 25 },
    [47] = { 30, 40 },
    [48] = { 24, 32 },
    [70] = { 42, 52 },
    [90] = { 29, 38 },
    [109] = { 50, 60 },
    [129] = { 40, 50 },
    [189] = { 28, 45 },  -- Friedhof 28-38, Bibliothek 29-39, Waffenkammer 32-42, Kathedrale 35-45
    [209] = { 44, 54 },
    [229] = { 55, 60 },  -- Untere 55-60, Obere 58-60
    [230] = { 52, 60 },
    [289] = { 58, 60 },
    [329] = { 58, 60 },
    [349] = { 45, 57 },  -- Wicked Grotto und Foulspore Cavern 45-53, Earth Song Falls 48-57
    [389] = { 13, 18 },
    [429] = { 58, 60 },
    [2959] = { 28, 33 },
    [2970] = { 35, 40 },
    [2974] = { 55, 60 },
    [2994] = { 48, 53 },
    [2998] = { 24, 29 },
    [2999] = { 15, 20 },
    [3001] = { 58, 60 },
    [3039] = { 40, 45 },
    [3065] = { 13, 20 },
  },
  entrances = {
    [33] = { { 1421, 0.448, 0.678 }, },
    [34] = { { 1453, 0.524, 0.7 }, },
    [36] = { { 1436, 0.425, 0.717 }, },
    [43] = { { 1413, 0.46, 0.364 }, },
    [47] = { { 1413, 0.429, 0.902 }, },
    [48] = { { 1440, 0.145, 0.142 }, },
    [70] = { { 1418, 0.443, 0.12 }, },
    [90] = { { 1426, 0.243, 0.398 }, },
    [109] = { { 1435, 0.695, 0.535 }, },
    [129] = { { 1413, 0.5, 0.92 }, },
    [189] = { { 1420, 0.826, 0.338 }, { 1420, 0.855, 0.315, 3 }, },  -- zweiter: Waffenkammer (im Spiel bestätigt)
    [209] = { { 1446, 0.387, 0.2 }, },
    [229] = { { 1427, 0.348, 0.84 }, },
    [230] = { { 1427, 0.348, 0.84 }, },
    [289] = { { 1422, 0.697, 0.732 }, },
    [329] = { { 1423, 0.3, 0.15, 1 }, { 1423, 0.44, 0.19, 2 }, },  -- Haupttor (Lebend), östlich Dienstboteneingang (Untot)
    [349] = { { 1443, 0.291, 0.625 }, },
    [389] = { { 1454, 0.526, 0.49 }, },
    [429] = { { 1444, 0.59, 0.45 }, },
    [2959] = { { 1416, 0.085, 0.593 }, },
    [2970] = { { 1434, 0.214, 0.279 }, },
    [2974] = { { 1447, 0.386, 0.332 }, },
    [2994] = { { 1445, 0.753, 0.141 }, },
    [2998] = { { 1437, 0.477, 0.562 }, },
    [2999] = { { 1420, 0.634, 0.674 }, },
    [3001] = { { 1449, 0.481, 0.061 }, },
    [3039] = { { 2548, 0.375, 0.373 }, },
    [3065] = { { 1455, 0.435, 0.52 }, },
  },
  bossLevels = {
    [222] = 26,
    [227] = 52,
    [228] = 51,
    [229] = 52,
    [231] = 52,
    [232] = 55,
    [233] = 56,
    [234] = 54,
    [235] = 54,
    [236] = 57,
    [237] = 57,
    [238] = 55,
    [239] = 55,
    [240] = 53,
    [241] = 55,
    [242] = 57,
    [243] = 57,
    [244] = 57,
    [245] = 59,
    [267] = 59,
    [268] = 58,
    [269] = 59,
    [270] = 59,
    [271] = 60,
    [272] = 59,
    [273] = 60,
    [274] = 59,
    [275] = 60,
    [277] = 60,
    [278] = 62,
    [343] = 57,
    [344] = 57,
    [345] = 57,
    [346] = 58,
    [347] = 60,
    [348] = 60,
    [349] = 61,
    [350] = 60,
    [361] = 61,
    [362] = 59,
    [363] = 59,
    [364] = 59,
    [365] = 59,
    [366] = 61,
    [367] = 60,
    [368] = 62,
    [378] = 30,
    [379] = 32,
    [380] = 32,
    [381] = 32,
    [382] = 34,
    [422] = 48,
    [423] = 48,
    [424] = 47,
    [425] = 49,
    [426] = 50,
    [427] = 50,
    [428] = 50,
    [429] = 51,
    [430] = 16,
    [431] = 16,
    [432] = 16,
    [433] = 16,
    [434] = 40,
    [435] = 39,
    [436] = 40,
    [437] = 41,
    [439] = 30,
    [440] = 30,
    [441] = 32,
    [443] = 33,
    [444] = 32,
    [445] = 34,
    [446] = 34,
    [447] = 37,
    [448] = 40,
    [449] = 40,
    [450] = 42,
    [464] = 20,
    [465] = 22,
    [466] = 24,
    [467] = 24,
    [468] = 24,
    [469] = 25,
    [470] = 25,
    [471] = 24,
    [472] = 57,
    [473] = 57,
    [474] = 58,
    [475] = 60,
    [476] = 60,
    [477] = 60,
    [478] = 62,
    [479] = 59,
    [480] = 60,
    [481] = 61,
    [482] = 58,
    [483] = 61,
    [484] = 62,
    [488] = 54,
    [492] = 55,
    [493] = 55,
    [547] = 40,
    [548] = 41,
    [549] = 40,
    [551] = 44,
    [552] = 45,
    [553] = 45,
    [554] = 47,
    [585] = 20,
    [586] = 20,
    [587] = 20,
    [588] = 21,
    [589] = 21,
    [590] = 21,
    [591] = 21,
    [592] = 22,
    [593] = 46,
    [594] = 46,
    [595] = 48,
    [596] = 46,
    [597] = 46,
    [598] = 45,
    [599] = 47,
    [600] = 48,
    [883] = 33,
    [1887] = 42,
    [2694] = 28,
    [2741] = 19,
    [2742] = 20,
    [2743] = 20,
    [2744] = 20,
    [2745] = 20,
    [2746] = 20,
    [2747] = 21,
    [2756] = 24,
    [2757] = 27,
    [2758] = 28,
    [2759] = 26,
    [2760] = 29,
    [2773] = 28,
    [2781] = 40,
    [2783] = 37,
    [2789] = 58,
    [2792] = 57,
    [2793] = 62,
    [2794] = 59,
    [2798] = 60,
    [2799] = 58,
    [2800] = 60,
    [2801] = 61,
    [2802] = 60,
    [2803] = 60,
    [2804] = 61,
    [2806] = 60,
    [2807] = 60,
    [2808] = 60,
    [2809] = 58,
    [2811] = 61,
    [2812] = 60,
    [2813] = 60,
    [2910] = 28,
    [2911] = 27,
    [2912] = 26,
    [2914] = 26,
    [2915] = 25,
    [2916] = 25,
    [3062] = 60,
    [3063] = 62,
    [3068] = 62,
    [3069] = 62,
    [3070] = 62,
    [3298] = 30,
    [3299] = 32,
    [3300] = 31,
    [3301] = 30,
    [3302] = 31,
    [3303] = 33,
    [3311] = 29,
    [3315] = 58,
    [3316] = 57,
    [3322] = 58,
    [3323] = 59,
    [3327] = 59,
    [3334] = 60,
    [3336] = 59,
    [3353] = 17,
    [3354] = 20,
    [3355] = 17,
    [3357] = 18,
    [3403] = 50,
    [3408] = 19,
    [3409] = 53,
    [3410] = 50,
    [3411] = 19,
    [3412] = 19,
    [3415] = 51,
    [3418] = 52,
    [3449] = 44,
    [3450] = 42,
    [3451] = 45,
    [3452] = 43,
    [3453] = 43,
    [3480] = 28,
    [3481] = 29,
    [3482] = 31,
    [3493] = 16,
    [3494] = 16,
    [3495] = 16,
    [3496] = 16,
    [3498] = 61,
    [3500] = 61,
    [3501] = 61,
    [3502] = 62,
    [3503] = 61,
    [3505] = 62,
    [3507] = 61,
    [3582] = 50,
    [3597] = 62,
    [3600] = 62,
    [3676] = 19,
  },
  -- Optionale Rar-Bosse in den Bosslisten (ns.BossData): zählen nicht zum Fortschritt und nie als Endboss.
  -- Versunkene Stadt (2970): Urtümlicher Elementar (3511); die übrigen sind Rare.
  rareBosses = {
    [473] = true,   -- Herdsänger Forresten (Stratholme)
    [2783] = true,  -- Ragglesnout (Hügel der Klingenhauer)
    [2794] = true,  -- Tsu'zee (Düsterbruch)
    [2799] = true,  -- Skul (Stratholme)
    [2795] = true,  -- Schwarzgardist-Schwertschmied (Stratholme, beschworen)
    [2796] = true,  -- Purpurroter Hammerschmied (Stratholme, beschworen)
    [2797] = true,  -- Ezra Grimm (Stratholme, beschworen)
    [2798] = true,  -- Postmeister Malown (Stratholme, beschworen)
    [3583] = true,  -- Avatar von Hakkar (Tempel von Atal'Hakkar, optional)
    [2912] = true,  -- Alter Serra'kis (Tiefschwarze Grotte, optional)
    [2913] = true,  -- Lorgus Jett (Tiefschwarze Grotte, nicht im Forever-Guide)
    [3312] = true,  -- Mana Wraith (Dalaran, nicht im Forever-Guide)
    [3415] = true,  -- The Questioner (Alcaz-Gefängnis, Geheimquest nach dem Endboss)
    [3504] = true,  -- King Op (Shaper's Terrace, nicht im Forever-Guide)
    [2800] = true,  -- Stonespine (Stratholme)
    [3070] = true,  -- Lord Valthalak (Schwarzfelsspitze)
    [3310] = true,  -- Lyn the Ignored (Dalaran)
    [3408] = true,  -- Lordaeron Captain (Ruinen von Lordaeron)
    [3511] = true,
    [3676] = true,  -- Miner Johnson (Todesminen)
  },
  -- Echte Rare unter den Rar-Bossen (spawnen nur mit Chance, Wowhead-Forever-Journal "(Rare)", docs/research/wowhead-forever,
  -- oder im Spiel bestätigt);
  -- beschworene und immer vorhandene optionale Bosse fehlen hier
  rareSpawns = {
    [473] = true,   -- Herdsänger Forresten (Stratholme)
    [2783] = true,  -- Ragglesnout (Hügel der Klingenhauer)
    [2794] = true,  -- Tsu'zee (Düsterbruch)
    [2799] = true,  -- Skul (Stratholme)
    [2800] = true,  -- Stonespine (Stratholme)
    [3676] = true,  -- Miner Johnson (Todesminen)
    [3408] = true,  -- Lordaeron Captain (Ruinen von Lordaeron, im Spiel bestätigt)
  },
  -- Flügel mit gemeinsamer Karten-ID: IDs wie in ns.BossData; Event-Bosse ohne Flügel (Stratholme 2795-2797) fehlen
  wings = {
    [189] = {  -- Scharlachrotes Kloster
      { 444, 2779 },        -- Friedhof: Thalnos
      { 446, 447 },         -- Bibliothek: Arkanist Doan
      { 448 },              -- Waffenkammer: Herod
      { 449, 450 },         -- Kathedrale: Weißsträhne
    },
    [229] = {  -- Schwarzfelsspitze
      { 267, 268, 269, 270, 271, 272, 274, 273, 275 },  -- Untere: Wyrmthalak
      { 3062, 3063, 3068, 3070, 3069 },                 -- Obere: Drakkisath
    },
    [329] = {  -- Stratholme
      { 2799, 2797, 473, 472, 474, 2798, 476, 2796, 475, 477, 478 },  -- Lebend: Balnazzar
      { 480, 479, 2795, 2800, 481, 482, 483, 484 },                   -- Untot: Baron Totenschwur
    },
    [429] = {  -- Düsterbruch
      { 2792, 343, 344, 345, 346 },                 -- Ost: Alzzin
      { 350, 347, 348, 2794, 349, 2793, 361 },      -- West: Prinz Tortheldrin
      { 362, 363, 364, 365, 366, 367, 368 },        -- Nord: König Gordok
    },
  },
  -- Ältere und neuere Encounter-IDs desselben Bosses (z.B. Todesminen 161-167 und 2741-2747; Abgleich über Dungeon
  -- und englischen Namen) -> eine gemeinsame ID der Gruppe; InstanceBosses gleicht eingehende IDs damit ab.
  encounterAliases = {
    [161] = 2741,
    [162] = 2742,
    [163] = 2743,
    [164] = 2745,
    [165] = 2746,
    [166] = 2744,
    [167] = 2747,
    [219] = 2916,
    [220] = 2915,
    [221] = 2704,
    [222] = 2913,
    [224] = 2912,
    [225] = 2911,
    [226] = 2910,
    [245] = 2790,
    [276] = 3062,
    [278] = 3063,
    [279] = 3068,
    [280] = 3069,
    [378] = 2769,
    [379] = 2768,
    [380] = 2770,
    [381] = 2771,
    [382] = 2772,
    [430] = 2732,
    [431] = 2733,
    [432] = 2734,
    [433] = 2735,
    [434] = 2780,
    [435] = 2782,
    [436] = 2784,
    [437] = 2785,
    [439] = 2774,
    [440] = 2775,
    [441] = 2776,
    [443] = 2778,
    [445] = 2779,
    [464] = 2748,
    [465] = 2749,
    [466] = 2750,
    [467] = 2751,
    [468] = 2752,
    [469] = 2753,
    [470] = 2754,
    [471] = 2755,
    [487] = 486,
    [488] = 3589,
    [491] = 490,
    [492] = 3583,
    [493] = 3584,
    [883] = 2777,
    [2697] = 2916,
    [2699] = 2915,
    [2710] = 2913,
    [2761] = 2916,
    [2762] = 2915,
    [2763] = 2704,
    [2764] = 2913,
    [2765] = 2912,
    [2766] = 2911,
    [2767] = 2910,
    [2825] = 2911,
    [2891] = 2910,
    [2899] = 2771,
    [2914] = 2704,
    [2925] = 2768,
    [2927] = 2770,
    [2928] = 2769,
    [2940] = 2772,
    [2956] = 3583,
    [2959] = 3584,
  },
  -- Boss ohne Gegenstück in ns.BossData (in keiner Bossliste: zählt als Kill, nicht zum Fortschritt)
  bossNames = {
    [277] = "Solakar Flamewreath",
  },
  -- Übliche Laufreihenfolge, wo der OrderIndex der Spieldaten nicht passt (gleiche IDs wie ns.BossData)
  bossOrder = {
    -- Zul'Farrak: Antu'sul zuerst, Velratha und Gahz'rilla (mit dem Schlaghammer beschworen) zum Schluss
    [209] = { 595, 596, 597, 598, 599, 600, 593, 594 },
    -- Tempel von Atal'Hakkar: Traumsense und Weber zuerst, Jammal'an vor dem Schatten, Hazzas/Morphaz bewachen den Endboss
    [109] = { 3582, 3588, 3587, 3583, 3589, 3586, 3585, 3584 },
    -- Stratholme: Lebend-Seite, dann Untot-Seite (wie wings); gilt vor dem ersten Kill
    [329] = { 2799, 2797, 473, 472, 474, 2798, 476, 2796, 475, 477, 478,
      480, 479, 2795, 2800, 481, 482, 483, 484 },
    -- Ab hier Reihenfolge der Wowhead-Forever-Dungeonguides (Stand 2026-12-04)
    -- Tiefschwarze Grotte: Kelris, Feuer-Ereignis, dann der optionale Serra'kis unter Wasser
    [48] = { 2916, 2915, 2914, 2913, 2911, 2912, 2910 },
    -- Stadt Dalaran: Kanalisation (Atrexis, Lyn), dann Stadt, Schatten des Erzmagiers im Turm
    [2959] = { 3311, 3310, 3298, 3300, 3299, 3302, 3301, 3312, 3303 },
    -- Versunkene Stadt: optionaler Urzeitelementar nach Var'Taka
    [2970] = { 3474, 3475, 3511, 3476, 3478, 3479 },
    [2974] = { 3315, 3316, 3322, 3336, 3323, 3327, 3334 },  -- Blackmaw Hold
    -- Alcaz-Gefängnis: der Inquisitor erst nach allen anderen (Geheimquest), Endboss Blazeroar
    [2994] = { 3410, 3403, 3418, 3409, 3415 },
    [2999] = { 3353, 3355, 3408, 3411, 3357, 3412, 3354 },  -- Ruinen von Lordaeron (Reihenfolge frei)
    -- Shaper's Terrace: nicht linear, Reihenfolge des Guides, Nanaya zum Schluss
    [3001] = { 3498, 3597, 3503, 3501, 3505, 3500, 3600, 3499, 3507, 3504, 3502 },
  },
  -- Endbosse, die durch bossOrder nicht mehr am Ende der Liste stehen
  endBosses = {
    [600] = true,  -- Häuptling Ukorz Sandskalp (Zul'Farrak)
  },
  -- Karten ohne festen Endboss (Bosse in beliebiger Reihenfolge): der letzte Pflichtboss schließt den Lauf ab
  anyOrderMaps = {
    [389] = true,  -- Ragefireabgrund (Gruppen töten Bazzalan oft vor Jergosh)
  },
  -- Rare ohne Encounter-ID: Erkennung über die NPC-ID des gestorbenen Gegners im Kampflog, nie Fortschritt
  rareNpcs = {
    [33] = {
      [3872] = "Deathsworn Captain",
    },
    [34] = {
      [1720] = "Bruegal Ironknuckle",
    },
    [43] = {
      [5912] = "Deviate Faerie Dragon",
    },
    [47] = {
      [4425] = "Blind Hunter",
      [4842] = "Earthcaller Halmgar",
    },
    [90] = {
      [6228] = "Dark Iron Ambassador",
    },
    [189] = {
      [6488] = "Fallen Champion",
      [6489] = "Ironspine",
      [6490] = "Azshir the Sleepless",
    },
    [209] = {
      [10080] = "Sandarr Dunereaver",
      [10081] = "Dustwraith",
      [10082] = "Zerillis",
    },
    [229] = {
      [9217] = "Spirestone Lord Magus",
      [9218] = "Spirestone Battle Lord",
      [9219] = "Spirestone Butcher",
      [9596] = "Bannok Grimaxe",
      [9718] = "Ghok Bashguud",
      [10376] = "Crystal Fang",
      [10509] = "Jed Runewatcher",
    },
    [230] = {
      [8923] = "Panzor the Invincible",
      [16059] = "Theldren",
    },
    [349] = {
      [12237] = "Meshlok the Harvester",
    },
    [2970] = {
      [260468] = "\"Pyromancer\" Braxton",
      [264172] = "Umbra",
      [264177] = "Gill",
    },
    [2974] = {
      [250034] = "Tunnelweb Matriarch",
      [269104] = "Moontouched Wanderer",
      [269111] = "Gortek the Apprentice",
    },
    [3039] = {
      [262716] = "Kroog",
    },
  },
}
