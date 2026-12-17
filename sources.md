# Data sources of Level Time

Level Time ships static game data (flight paths, flight times, ship and zeppelin routes, instance data, dungeon
bosses, map coordinates, speedrun records). Generated data files say in their first lines where they come from and
when they were built. This page lists all the sources.

## 1. Our own data extractor

We collect game data ourselves while playing, with a small developer addon that we use only on our own machines. It is
not part of Level Time and is never published.

- It records what the game client shows us during normal play: creatures (name, level, health, where they were seen,
  experience per kill, what they drop), quests (who starts and ends them, objectives, rewards, experience and money per
  character level, where objectives progress), items, vendors, trainers, flight masters and flight times, dungeon
  entrances, bosses, experience per level and from exploring, and which spells creatures in dungeons cast (from the
  combat log or the damage meter, to verify the spell IDs of the boss and trash mechanics).
- Collection happens only through the official addon API of the game client, on our own characters; other players
  are skipped.
- We use the collected data to build and verify the data files Level Time ships. The measured flight times
  (`Assist/FlightTimesData.lua`) also come from our own flights, recorded with Level Time itself.
- A local tool (`tools/extractor`) exports the collected data to JSON and compares it with our hand-maintained
  dungeon guide, dungeon database and mechanics; it only reports, it never changes a shipped file.

## 2. Public game data from wago.tools

Static client data (DB2 tables) comes from the public database at <https://wago.tools>, per game version (Retail,
Classic Era, Anniversary, WoW Forever). Our generator `tools/flights` (`make flights`) reads the tables and writes:

- flight paths and flight master names (`Assist/FlightPathsData/`, `Assist/FlightNamesData/`)
- ship and zeppelin routes (`Assist/TransportData/`)
- instance resets, group sizes and level ranges (`Assist/InstanceData/<flavor>.lua`)
- dungeon bosses in order (`Assist/BossData/`)
- map coordinates (`Assist/MapCoordsData/`)
- world map overlay tiles of unexplored areas, Forever and Classic Era only (`Assist/MapOverlayData/`; DB2 WorldMapOverlay, WorldMapOverlayTile)

Each of these files names the game build it was generated from.

By hand (one-time export, 2026-12-08): English names of the Alterac Valley and Arathi Basin objectives (DB2 AreaPOI, Classic Era) for shared capture times (`BattleTime/Assist/BattlegroundPoiNames.lua`).
Battleground capture times (`BattleTime/Assist/BattlegroundStatus.lua`, LT-617/LT-618/LT-621, 2026-12-08): Alterac Valley 300 s and Arathi Basin 60 s measured in our own debug log; Darkspear Islands 60 s is an unverified assumption (shown with `~`) until the addon has learned the real time from announced assaults (`BattleTime/Tracking/BattlegroundLearned.lua`). The assault wording stems per language in `BattleTime/Assist/BattlegroundAnnounce.lua` are our own guesses; the real wording is checked in game (`LT618.bg.announce`). Held-state map icons (18/20, 23/25, 28/30, 33/35, 38/40) follow the same texture index scheme as the contested icons already used.
Battleground map, flag carriers and alarm (`BattleTime/UI/BattlegroundMap.lua`, `BattleTime/Assist/BattlegroundAlarm.lua`, LT-630/LT-599/LT-602, 2026-12-08): map art from `C_Map.GetMapArtLayers`/`GetMapArtLayerTextures`, objective positions and icons from `C_AreaPoiInfo` (normalized API positions, no own coordinate table), flag positions from `GetNumBattlefieldFlagPositions`/`C_PvP.GetBattlefieldFlagPosition` (Blizzard `BattlefieldFlagDataProvider` technique); drawing approach follows the Fojji Core reference (`FojjiCore_Battlegrounds/Chart.lua`), own implementation. Alarm uses the existing assault announcements and map icons; whether flag positions are readable in combat on Forever is unverified (`LT599.bg.flag`).
Battleground win forecast (`BattleTime/Assist/BattlegroundForecast.lua`, LT-619, 2026-12-08): Arathi Basin goal 2000 points and the fallback point rates (Arathi Basin 10 points every 12/9/6/3 s for 1 to 4 bases and 30 per second for 5; Darkspear Islands 1/1.5/2/10 points per second for 1 to 4 bases) are the values of the Fojji Core reference (`FojjiCore_Battlegrounds/Init.lua` BG.Defs pace); measured rates from `BattlegroundLearned` replace them. The forecast technique (event simulation over the running captures) follows the Fojji Core reference idea, own implementation. Alterac Valley general NPC ids 11948 Vanndar Stormpike, 11949 Captain Balinda Stonehearth, 11946 Drek'Thar, 11947 Captain Galvangar (`BattleTime/Assist/BattlegroundBosses.lua`, LT-626) are public game data; the Alterac Valley reinforcement widget wording is unverified (`LT595.bg.widgets`).

## 3. Speedrun records

The world records shown by the speedrun features come from the public API of <https://www.speedrun.com>
(`tools/records`, `make records`, written to `Speedrun/SpeedrunRecords.lua`).

## Hand-maintained data

`Assist/InstanceData/forever_guide.lua` (WoW Forever dungeon level ranges, entrances and boss levels) is maintained by
hand. It is being checked against, and will be replaced by, data from our own extractor. Its boss run order
(`bossOrder`, `wings`) and optional bosses follow the dungeon pages on warcraft.wiki.gg (Stratholme, Sunken Temple, Dire
Maul West) and the Wowhead WoW Forever dungeon guides (Blackfathom Deeps, City of Dalaran, The Drowned City, Blackmaw
Hold, Alcaz Prison, Ruins of Lordaeron, The Shaper's Terrace, Krol'dok Stronghold), Stand 2026-12-04.

`Tracking/ClassQuests.lua` (Classic Era / WoW Forever class quests: level, learned spell IDs, reward item IDs) is
maintained by hand from the class quest pages on warcraft.wiki.gg (Druid, Hunter, Paladin, Rogue, Shaman, Warlock,
Warrior quests); spell and item IDs checked on wowhead classic. Stand 2026-11-14; WoW Forever not checked separately.

`Assist/InstanceData/attunements.lua` (key and attunement quest chains: Shadowforge Key, Seal of Ascension, Skeleton
Key, Molten Core, Onyxia) is maintained by hand. It names only the last quest of each chain; the steps come from the
prerequisites in the dungeon database (section 4). The Skeleton Key chain was missing there and was added by hand to
`dungeon_db.lua` (quests 5533, 5537, 5538, 5801, 5803 Alliance; 838, 964, 5514, 5802, 5804 Horde) from
warcraft.wiki.gg (Araj's Scarab) and the quest series on wowhead classic; quest levels from the wiki, required level
55 only confirmed for Araj's Scarab, giver NPCs 11056/11057 without coordinates. Stand 2026-11-15; all chains are
Classic data and unconfirmed for WoW Forever (marked in game).

`BattleTime/Assist/BattlegroundFlags.lua` (Warsong Gulch dropped flag, LT-671): the return time of a dropped flag
(10 s) and the meaning of score widget state 2 ("flag carried") come from the Forever BG addon (vanities/ForeverBG,
`Battlegrounds.lua`, technique only); the flag carriers in `arena1`/`arena2` come from WSGForever (lichuu/WSGForever,
`Carriers.lua`). Not confirmed by Blizzard data; checked in game with `LT670.bg.carriers` and `LT671.bg.flagState`.
Stand 2026-12-09.

## 4. Dungeon database

`Assist/InstanceData/dungeon_db.lua` (`ns.DungeonDB`: dungeon quests, instance NPCs, boss loot, quest objectives) and the boss NPC IDs in
`Assist/InstanceData/boss_npcs.lua` are maintained by + using the data Level Time Data Extractor, which logs everything while playing.

Item qualities come from the DB2 table `ItemSparse` on wago.tools (section 2); WoW Forever loot was confirmed against the Wowhead WoW Forever dungeon guides (2026-11-14, section 5); the quest assignment of the new Forever dungeons was checked against the same guides (2026-11-16) and the Alcaz Prison quest chains were added by hand.

## 5. Guide research (boss and trash mechanics)

`Assist/InstanceData/mechanics.lua` (`ns.Mechanics`, Classic Era and WoW Forever only) is generated by `tools/mechanics`
(`make mechanics`) from our own guide research in `docs/research/mechanics/*.json` (one file per Classic dungeon or
raid; every file present is read, new instances just add a file). Each file lists bosses, rares and trash with NPC ID
and short tips per ability (spell ID, type, English and German text); the sources used are named in each file's
`sources` field, entries marked `unverified` are less certain. Files whose German texts use
ae/oe/ue/ss instead of umlauts are corrected by an explicit word list in the tool. German clients show the German tip,
all other clients the English one (no French or Spanish tips).

Version per line (LT-56): a line without `version` applies to both flavors (Classic research as the basis for WoW
Forever); `"version": "classic"` keeps it off Forever (spell ID missing in the Forever build or ability changed there),
`"version": "forever"` shows it only on Forever. Hall of Thanes (2026-11-14): NPC and spell IDs, abilities and loot per
boss checked against the Wowhead WoW Forever dungeon guide (facts in our own words). `"verified": true` marks a both-flavor line that a Forever source
confirms (same boss, same spell ID on foreverchanges.pro, checked 2026-11-14); on Forever, unconfirmed lines get a grey
"taken from Classic" hint in the tooltip. `make mechanics ARGS=-spellcheck` checks every Forever line's spell ID
against the newest Forever build's `SpellName` table on wago.tools (section 2). Forever-only dungeons (City of Dalaran,
Excavation Site: Wetlands, Hall of Thanes, Ruins of Lordaeron) are written in our own words from the boss notes on
foreverchanges.pro, NPC IDs from the dungeon database (section 4); these files have no `instanceMapID`.
Hyjal Summit (Forever raid, `instanceMapID` 2981, LT-759, 2026-12-17): spell IDs, names and tooltips (enUS/deDE) from the
Forever DB2 `SpellName`/`Spell` tables on wago.tools (build 1.60.1.71427), encounter list from `DungeonEncounter`, boss NPC
IDs from the Wowhead WoW Forever search. Which abilities belong to which boss was suggested by a Fojji raid WeakAura
(all rights reserved); only its spell IDs served as pointers, no texts, timers or cast times were taken, and the tips are
our own words from the Blizzard tooltips. Bandalar's tips come from our own raid experience; his spell IDs
1250316 and 1250462 were picked by name next to his spawn aura 1250289 and are unconfirmed. Council of Thorns and Time-Lost Battalion stay unshipped (`npcID` 0) until
their member NPC IDs are known.

Wowhead WoW Forever dungeon guides tips for abilities added from these pages are written in our
own words. The "Dungeon Levels" table of the overview page is the source of the level ranges in `forever_guide.lua`
(widest wing range per map). No Wowhead guide existed for The Drowned City, Krol'dok Stronghold, Alcaz Prison, Blackmaw
Hold, Shaper's Terrace, and for the Scarlet Monastery wings other than the Cathedral.

Wowhead Forever dungeon journal gap check (LT-354 to LT-385, 2026-11-18): spell lines the journal lists but our research lacked were added in our own words (Wailing Caverns, The Deadmines, Shadowfang Keep, Blackfathom Deeps, Razorfen Kraul, The Stockade, Gnomeregan, Hall of Thanes, Ruins of Lordaeron, Scarlet Monastery Library/Armory/Cathedral, Dire Maul North, Stratholme). Where the journal names another rank ID than the guide's own ability table for the same boss ability (Ragefire Chasm Cleave/Uppercut/Fire Nova/Immolate/Curse of Weakness, Deadmines Cleave, Balnazzar Sleep), the guide table ID stays; Sleep (700) for Lady Anacondra and Lord Pythas and Battle Shout (11549) for Houndmaster Loksey follow the guide table. Not taken over: Wailing Caverns quest 3369 (page gives no giver data or required level), the "Fire of Aku'Mai" journal event, journal level range differences (the overview table stays the source).

Forever-own dungeons without Wowhead guide (LT-59, 2026-11-16): boss tips for Alcaz Prison, Krol'dok Stronghold, The Drowned City, Shaper's Terrace and Blackmaw Hold are written in our own words from early-clear reports on warcraftmaps.com, conquestcapped.com, daybreakforever.com, wowclassicforever.info (and a mobalytics.gg search summary); boss NPC IDs come from `boss_npcs.lua` (section 4), none of these pages gives spell IDs, so all lines use spell ID 0 and are Forever-only without a Forever-confirmed mark. wowforevertalents.com lists no abilities for these dungeons. The Highland Horror NPC ID (260808) comes from its Wowhead WoW Forever NPC page, its two abilities from the Warcraft Wiki. Many encounters have no reported abilities yet and stay without a line.

Alcaz Prison (LT-376, 2026-11-21): boss and trash spell IDs and abilities from our offline extraction of the Wowhead WoW Forever Alcaz Prison guide 35355 (2026-11-17), tactics in our own words; quests 95264, 96335, 96369 and the trash NPC IDs from the same guide and its quest pages. Trash NPC levels (49-54) are the dungeon's recommended range, not confirmed. Katerina's Backstab stays a single-source, unverified report.

Dire Maul East (LT-380, 2026-11-21): boss abilities of Lethtendris, Hydrospawn, Alzzin and the optional boss Isalien (NPC 16097) with spell IDs from the Wowhead WoW Forever dungeon journal notes, descriptions in our own words, marked unverified; Isalien level and loot not known.

Blackrock Depths (LT-377, 2026-11-21): journal spell lines missing from our research added in our own words (Ring of the Law bosses, Gerstahn, Fineous, Loregrain, Incendius, Phalanx, Seven dwarves, Moira, Stilgiss, Verek); journal rank IDs that differ from the guide table (Whirlwind, Mortal Strike, Shadow Bolt Volley, Polymorph, Arcane Explosion, Magma Splash, Burning Spirit) not taken over; Ironfoe tip paraphrased, unverified. Quests and NPC levels checked against the notes, no change.

Dire Maul West (LT-381, 2026-11-21): Concussive Shot (Illyanna Ravenoak), Enrage (Immol'thar) and the abilities of the rares Tsu'zee and Lord Hel'nurath from the Wowhead WoW Forever dungeon journal notes (2026-11-17), described in our own words; guide table IDs kept.

Upper Blackrock Spire (LT-379, 2026-11-21): boss abilities and spell IDs (Emberseer, Beast, Goraluk, Rend, Drakkisath, Jed Runewatcher) reconciled against the Wowhead WoW Forever journal notes, in our own words; guide table IDs kept where the journal differs (Fire Nova, Berserker Charge, Flame Breath). Levels of Rend, Drakkisath and Valthalak still unknown.

Lower Blackrock Spire (LT-378, 2026-11-21): journal and guide spell lines missing from our research added in our own words (Voone, Mor Grayhoof, Urok, Wyrmthalak, Firebrand Invoker), Throw Axe and Mark of Flames IDs filled, guide table IDs kept where the journal differs, unconfirmed effects marked unverified; Vosh'gajin and Voone level 59 and Seal of Ascension giver Vaelan (NPC 10296) from the same notes, not yet confirmed in game.

Krol'dok Stronghold (LT-386, 2026-11-21): spell IDs, three trash entries (Twilight Outrider 258102, Krol'dok Shaman 257888, Krol'dok Centurion 257885) and quest 94877 Saving Sunnyglade with its giver from the offline Wowhead WoW Forever guide notes (krol-dok-stronghold.md, written after the LT-59 tips); unverified: quest level (copied from sibling quest 94881), NPC levels, Zarmok Sunder Armor ID, Ashka's wolf abilities.

Zul'Farrak (LT-373, 2026-11-21): boss spell IDs and abilities (Antu'sul, Zum'rah, Nekrum, Sezz'ziz, Bly, Velratha, Ukorz) from the Wowhead WoW Forever journal notes, in our own words and marked unverified; Shadow Bolt 15537 placed on Nekrum (notes list it for Nekrum and Sezz'ziz together); Healing Ward, zombie and Water Bolt IDs still open.

Maraudon (LT-374, 2026-11-21): Tinkerer Gizlock Shoot (6660) and Meshlok the Harvester Strike (13446) from the Wowhead WoW Forever guide table notes, our own wording, unverified; journal-only rank IDs not used (guide table IDs kept).

Scholomance (LT-383, 2026-11-21): missing boss abilities and the Argent Dawn key chain quests 5066, 5092, 5093, 5096, 5097, 5098, 5505, 5511 with givers and quest levels from the offline Wowhead WoW Forever notes, our own wording; ability effects unverified, minimum levels of the new quests estimated (50/55), giver of 5066/5093 unknown, variants 5090/5091/5094/5095 not added.

The Temple of Atal'Hakkar (LT-375, 2026-11-21): Shield Spike, Renew, Thorns Aura and Flamestrike plus the Revantusk quests 7845-7847, 7849, 7850, 7861, 7862 (levels, chain, givers 14736/14741/14757, kill targets of 7861/7862) from the Wowhead WoW Forever notes (2026-11-17), our own wording, guide table IDs kept; faction set to Horde (Revantusk Village); unverified: Renew/Thorns Aura effects, minimum levels (set to quest level), giver of 7861/7862, objectives of 7846/7849/7850, coordinates.

Uldaman (LT-372, 2026-11-21): Intercept, Harsh Winds and Lightning Bolt spell IDs, quests 2203, 2501, 2439, 2440 with factions, givers 6868 and 1470, and Ironaya level 40 from the Wowhead WoW Forever notes, our own wording; unverified: minimum levels of the new quests (copied from their predecessors), givers of 2439/2440, ability effects; quest 2431 missing (no data).

Scarlet Monastery Graveyard (LT-368, 2026-11-21): abilities of Azshir, Fallen Champion, Ironspine and Thalnos' Flame Spike from the Wowhead WoW Forever journal and guide notes, our own wording, unverified; Thalnos Shadow Bolt set to the guide table ID 9613.

The Drowned City (LT-367, 2026-11-21): spell IDs and abilities of Zul'Alai, Var'Taka, Captain Dreadrise, Deathless Marrow, Primeval Elemental, Min'loth and Gill from the Wowhead WoW Forever guide notes (effects paraphrased, also using warcrafttavern notes), unverified; boss NPC IDs stay from our database (the guide lists 269586, 263886, 260243 for Marrow, Primeval Elemental, Min'loth).

City of Dalaran (LT-366, 2026-11-21): quest giver Rexxie Copperclutch (268743, Horde, inside the instance, no coordinates) for 96987 and the boss abilities Strike, Arcing Smash, Arcane Explosion, Slow and Raise Dead (Lyn) from the Wowhead WoW Forever journal and guide notes, our own wording, unverified; guide table IDs kept over journal IDs.

Excavation Site: Wetlands (LT-365, 2026-11-21): Infected Wound (Shadetooth adds), Arcing Smash, Knock Away and War Stomp (Relic Guardian) from the Wowhead WoW Forever journal and guide notes, our own wording, effects unverified; guide table IDs kept (Enrage, Thunderclap). Open: whether quest 469 Daily Delivery is a prerequisite of Highland Hides (98815).

`Assist/InstanceData/bags.lua` (`ns.BagData`: quests with a bag reward and enemies that drop a bag): quest givers, coordinates and prerequisites are updated by hand aswell as recorded using the Data Extractor. Quest chains leading to a bag quest (`leadsTo`): "Mending Communications" (93197, 93406 to 93269, 2026-12-12) from the Wowhead WoW Forever series box and NPC pages; Mount Hyjal = uiMapID 2482 (DB2 UiMap from wago.tools, build 1.60.1.70888). Red Bag chain (84135, 84137, 84138 to 84146, 16 slots) from Wowhead WoW Forever quest/NPC/object pages and its guide "Earn a Free 16-Slot Bag from a Former SoD Questline"; prerequisites 84135 to 84137 and 84138 to 84146 follow the guide order (Wowhead lists none), Sebastian Jurgens (228956) has no known location. Reputation vendor bag Barkskin Satchel (262801, Dala Fairmaw 256629, Honored with Barkskin Burrow) and intro quest 93952 (Brerufa 256978) from Wowhead WoW Forever item/NPC pages (2026-12-12).
