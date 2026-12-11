# Bossmods: Datenquellen für Bosskampf-Helfer auf WoW Forever und Retail

Stand: 2026-12-10. Frage: Welche Quellen für Bossfähigkeiten, Timer, Zauberwarnungen, Phasen, Debuffs auf Spielern und Adds kann ein Addon auf **WoW Forever** (16001, Spieltyp `camelot`) und **Retail** (12.x, Spieltyp `standard`) noch lesen? Was muss unser Sammler (`LevelTimer_DataExtractor/`) heute Abend im Raid mitschneiden?

Untersucht (Klon `--depth 1`, nur gelesen, kein Fremdcode ausgeführt oder übernommen):
- **BigWigs** (`BigWigsMods/BigWigs`, Kern, Plugins, Loader, ein Midnight-Modul), **BigWigs_Forever** (`BigWigsMods/BigWigs_Forever`) und **LittleWigs** (Ordner `Forever/`).
- **DBM**: `DeadlyBossMods/DeadlyBossMods` (DBM-Core) und `DeadlyBossMods/DBM-Vanilla` (enthält die Forever-Module). Ein eigenes Repo „DBM-Forever“ gibt es nicht.
- **ForeverAuras** (`neroxrw/foreverauras`), nur Encounter- und Bossmod-Teile.
- **Fojji Core** in der lokalen Forever-Installation (`AddOns/FojjiCore*`, v4.1.0 RaidTools).
- Blizzards UI-Code `.cache/wow-ui-source/{forever,live}/Interface` (forever: Stand 2026-11-13, live: 2026-11-04) und warcraft.wiki.gg („Secret Values“, „Patch 12.0.0/API changes“).

Pfade: Bossmods relativ zum jeweiligen Repo, Blizzard relativ zu `Interface/AddOns/`, Fojji relativ zu `AddOns/`, unsere relativ zum Repo-Root. Abkürzung **Doku** = `Blizzard_APIDocumentationGenerated/<Datei>`.

**Methodik.** Vollständig gelesen: BigWigs `Plugins/Timeline.lua` (Teil ab Zeile 280), `BigWigs_Forever` (ganz), LittleWigs `Forever/BlackrockSpire/PyroguardEmberseer.lua`, DBM-Vanilla `BarrowDeeps/Chillhowl.lua` und `WellofSorrow.lua` (Kopf und Timerlogik), Fojjis Timeline-Recorder (`FojjiCore_RaidTools/RaidPacks.lua:2022-2420`) und `FojjiCore/Forever/Timers.lua`. Abschnittsweise und per `grep`: BigWigs `Core/BossPrototype.lua`, `Plugins/Messages.lua`, `Plugins/Sound.lua`, `Loader.lua`, die `.toc`-Dateien, `TheVoidspire/Crown.lua` (Kopf, 178-300, 700-800), DBM `DBM-Core.lua`, `modules/EncounterEvents.lua`, `modules/CombatDetection.lua`, `modules/objects/BossMod.lua`, die MC-Module von DBM-Vanilla, ForeverAuras `BossMods.lua`. Nicht gelesen: WeakAuras Retail, Blizzards eigene Verbraucher `Blizzard_EncounterTimeline`/`Blizzard_EncounterWarnings` (nur `.toc` und Treffer), DBM-GUI, die Optionen der Bossmods.

**Was „belegt“ heißt** (Spalte „Beleg“):
- **Doku**: Funktion, Event, Payload und Secret-Flags stehen so in der Forever-Doku. forever und live sind für alle Encounter-, Kampflog-, NamePlate-, RestrictedActions- und SecretPredicateAPI-Dateien **identisch** (`diff -q`). Unterschiede gibt es nur in DamageMeter (`specIconID` in Forever geheim), Unit, UnitAura, ChatInfo und SecretPredicates, aber keinen, der Bossdaten betrifft.
- **Quelle**: in Blizzards UI-Code nachgelesen.
- **nur Addon-Kommentar**: steht nur als Behauptung bei BigWigs, DBM oder Fojji. Das ist ein Kandidat für einen Debug-Check, kein Fakt.

**Wichtig:** Dass eine API in der Forever-Doku steht, heißt **nicht**, dass Forever sie mit Daten füllt (siehe 1.1).

---

## 0. Kurz: was wir damit machen können

- **Forever hat keine Blizzard-Bossleiste und keine Boss-Warnungen.** Die APIs (`C_EncounterTimeline`, `C_EncounterWarnings`, Events `ENCOUNTER_TIMELINE_*`, `ENCOUNTER_WARNING`) stehen in der Forever-Doku. Die Blizzard-Addons, die sie anzeigen, laden aber nur auf `standard` (`Blizzard_EncounterTimeline.toc:2`, `Blizzard_EncounterWarnings.toc`), und `InterfaceOverrides.HasBossWarnings()` gibt auf Camelot `false` zurück (`Blizzard_SettingsDefinitions_Frame/Camelot/InterfaceOverrides.lua:44-46`, Mainline: `true`). BigWigs lädt sein Timeline-Plugin nur auf `standard` (`Plugins/BigWigs_Plugins.toc:59`). DBM meldet die Timeline-Events nur bei `isRetail` an (`DBM-Core.lua:2153-2161`). Der DBM-Autor schreibt wörtlich: „No combat log, boss unit or timeline events on Forever: everything runs from ENCOUNTER_START (timings from 3 pulls)“ (DBM-Vanilla `BarrowDeeps/WellofSorrow.lua:10`). Fojjis Timeline-Recorder ist ausgeblendet (`FojjiCore/Options.lua:4`: `Addon.Hidden = { timeline = true }`). → Unser `Collect/BossTimeline.lua` („beste Vorlage für Bossfähigkeits-Timer“) ist auf Forever **unbewiesen und vermutlich leer**. Das klärt der Check `LT708.raid.timelineLive`.
- **Retail hat die Bossleiste.** Dort ist sie *die* Timerquelle: Dauer, Ereignis-ID und Quelle sind nie geheim, Zaubername, Zauber-ID und Symbol sind während des Encounters geheim (Doku `EncounterTimelineDocumentation.lua:585-598`). BigWigs ordnet Ereignisse über **Dauer + Reihenfolge + Phase** eigenen Leisten zu (`TheVoidspire/Crown.lua:10, 180-188, 235-300`).
- **Kampflog gibt es auf beiden Clients nicht.** Retail 12.0: „COMBAT_LOG_EVENT_UNFILTERED will error when trying to register them“ (Wiki „Patch 12.0.0/API changes“). Beide Docs kennen `GetCurrentEventInfo` nur in `C_CombatLogSecure` (`Environment = "SecureOnly"`) und als leeren Stub in `C_CombatLogInternal`. BigWigs schaltet `boss:Log`/`boss:Death` auf beiden ab (`Core/BossPrototype.lua:1519, 1552`: `if isModern then return end`), DBM ebenso (`DBM:IsRestricted() = isRetail or isForever`, `DBM-Core.lua:475-477, 2146-2151`). → **Der Kopf von `Collect/BossCombatLog.lua` („Era, Retail“) stimmt für Retail nicht.** Er läuft nur auf Era.
- **Was auf Forever wirklich trägt** (Technik der DBM-Forever-Module):
  1. Uhr ab `ENCOUNTER_START` mit vorab gemessenen Abständen;
  2. Neu-Synchronisieren an `UNIT_SPELLCAST_*` des Bosses, erkannt über **Kanalisierung oder Zauberlänge**, weil die Zauber-ID geheim ist. Der Boss wird über `UnitLevel == -1` und `UnitCanAttack` erkannt, nicht über GUID oder NPC-ID (`Chillhowl.lua:58, 71-108`);
  3. „Auf dir“ über `C_UnitAuras.AddAuraSound` mit bekannten Debuff-IDs (`AddAuraSoundOption`, z. B. MC `Geddon.lua:26-29`);
  4. das Opfer über `UNIT_TARGET` des Bosses. Es wird nur angezeigt (`SetAlphaFromBoolean`, `SecretShowByUnit`), nie verglichen (`Chillhowl.lua:32-49, 79-100`).
- **Die Lage der Forever-Bossmods ist dünn:** BigWigs_Forever = nur Onyxia, und dort nur „Phase 1“ beim Pull (`OnyxiasLair/Onyxia.lua`). LittleWigs_Forever = ein Modul (Glutseher, Aufwärm-Leiste aus `CHAT_MSG_MONSTER_EMOTE`). DBM-Vanilla: Barrow Deeps mit zwei echten Modulen, Hyjal 13 Stubs zu je 8 Zeilen, MC/BWL nur Aura-Töne. **Ein Forever-Bosshelfer hätte kaum Konkurrenz. Die Daten müssen wir selbst messen.**
- **Akuter Befund für heute Abend:** `Collect/BossCasts.lua` und die Spawn-Zeilen in `Collect/BossUnits.lua` verwerfen jede Zeile, deren `UnitGUID` geheim ist. `UnitGUID` ist `SecretWhenUnitIdentityRestricted`: geheim für Einheiten, die weder spielergesteuert noch in der Gruppe sind (Doku `UnitDocumentation.lua`, `SecretPredicatesDocumentation.lua`). Damit fehlen im Kampf vermutlich alle Boss-Zauberzeilen, also genau die Zeitdaten, von denen die DBM-Forever-Module leben. Behebung siehe 4.2, Punkt 1.
- **Lizenzen:** BigWigs und BigWigs_Forever: „All Rights Reserved: You are free to fork and modify on GitHub, please ask us about anything else“ (`BigWigs.toc`, `BigWigs_Forever.toc`). DBM und DBM-Vanilla: „All Rights Reserved“ (`LICENSE`). Fojji Core: „All rights reserved“ (`FojjiCore/LICENSE.txt`). ForeverAuras: GPL-2. Wir (Apache-2.0) übernehmen **keinen Code und keine Timerwerte**. Hier stehen nur Techniken und öffentliche API-Fakten. Timer messen wir selbst mit dem Mitschnitt.

---

## 1. Lage je Client

### 1.1 Warum „in der Doku“ ≠ „auf Forever aktiv“

| Hinweis | Fundstelle |
|---|---|
| Bossleisten-UI lädt nicht auf Forever | `Blizzard_EncounterTimeline/Blizzard_EncounterTimeline.toc:2` `## AllowLoadGameType: standard` (forever-Klon) |
| Boss-Warnungs-UI lädt nicht auf Forever | `Blizzard_EncounterWarnings/Blizzard_EncounterWarnings.toc` `## AllowLoadGameType: standard` |
| Einstellungen „Kampfwarnungen“ fehlen auf Forever | `Blizzard_SettingsDefinitions_Frame/AdvancedOptions.lua:98` fragt `HasBossWarnings()`, Camelot → `false` |
| Schadensmesser lädt auf Forever | `Blizzard_DamageMeter.toc` `## AllowLoadGameType: standard, camelot` |
| Feature-Schalter vorhanden | `C_EncounterTimeline.IsFeatureAvailable/IsFeatureEnabled`, `C_EncounterWarnings.IsFeatureAvailable/IsFeatureEnabled`, `C_InstanceEncounter.ShouldShowTimelineForEncounter` (Doku). Ihr Rückgabewert auf Forever ist unbekannt → Check. |

### 1.2 Geheim-Regeln, die Bossdaten betreffen (Forever-Doku `SecretPredicatesDocumentation.lua`)

| Prädikat | Wann geheim | Trifft |
|---|---|---|
| `SecretInChatMessagingLockdown` | bei Encounter-, M+- oder PvP-Beschränkung **und auf kommunikationsbeschränkten Karten wie Dungeon und Raid**, also im Raid auch vor dem Pull | `CHAT_MSG_MONSTER_YELL/EMOTE/SAY/WHISPER/PARTY`, `CHAT_MSG_RAID_BOSS_EMOTE/WHISPER`, `START_PLAYER_COUNTDOWN` |
| `SecretWhenUnitSpellCastRestricted` | wenn die Einheit nicht der Spieler oder sein Begleiter ist; einzelne Zauber können „nie/immer geheim“ sein | `UNIT_SPELLCAST_*`, `UnitCastingInfo`, `UnitChannelInfo` |
| `SecretWhenUnitIdentityRestricted` | wenn die Einheit nicht spielergesteuert und nicht in der Gruppe ist; zusammengesetzte Kürzel (`boss1target`) sind geheim, sobald ein Glied es ist | `UnitGUID`, `UNIT_DIED` |
| `SecretWhenUnitComparisonRestricted` | auf addon-beschränkten Karten; Vergleiche mit zusammengesetzten Kürzeln immer | `UnitIsUnit` |
| `SecretWhenAurasRestricted` / `SecretWhenUnitAuraRestricted` | bei Kampf-, Encounter-, M+- oder PvP-Beschränkung | `UNIT_AURA`, Aura-Abfragen |
| `SecretWhenEncounterEvent` | ohne Beschreibung in der Doku; laut BigWigs-Kommentar sind die Felder während des Encounters geheim | `ENCOUNTER_TIMELINE_EVENT_ADDED`, `GetEventInfo` |
| `SecretWhenInCombat` | bei Kampfbeschränkung | `C_DamageMeter.GetCombatSession*` |

Ohne Secret-Flag (Doku): `UnitLevel`, `UnitCanAttack`, `UnitClassification`, `UnitExists`, `UnitAffectingCombat`, die Payloads von `ENCOUNTER_START/END`, `BOSS_KILL`, `INSTANCE_ENCOUNTER_ENGAGE_UNIT`, `UNIT_TARGETABLE_CHANGED`, `UNIT_TARGET`, `RAID_BOSS_EMOTE/WHISPER` (text, playerName, displayTime), `ENCOUNTER_STATE_CHANGED`. Restriktionstypen (`RestrictedActionsConstantsDocumentation.lua:26-31`): Combat 0, Encounter 1, ChallengeMode 2, PvPMatch 3, Map 4, Chat 5. Addon-Nachrichten können mit `Enum.SendAddonMessageResult.AddOnMessageLockdown` (11) scheitern (`ChatConstantsDocumentation.lua:165`).

---

## 2. Quellen-Tabelle

Spalten „aK / iK / Inst“: lesbar außerhalb des Kampfs / im Kampf / in der Instanz (Dungeon, Raid). ✓ lesbar, ✗ geheim, ? ungeklärt.

| # | Quelle | forever / live | aK / iK / Inst | Bossinfo | Nutzung heute | Beleg |
|---|---|---|---|---|---|---|
| Q1 | `ENCOUNTER_START(encounterID, name, difficultyID, groupSize)`, `ENCOUNTER_END(…, success, encounterUnitStatus)`, `BOSS_KILL` | ✓ / ✓ | ✓ / ✓ / ✓ | Pull, Kill/Wipe, Uhr-Null für alle Timer | DBM-Kampferkennung `modules/CombatDetection.lua:97, 329-351`; Forever-Module starten alles in `OnLimitedCombatStart` (`CombatDetection.lua:1030-1037`, `Chillhowl.lua:62`); BigWigs `SetEncounterID`/`OnEncounterStart` (`BigWigs_Forever/OnyxiasLair/Onyxia.lua:8, 40`); Fojji `RaidPacks.lua:2333` | Doku `EncounterInfoDocumentation.lua` (keine Secret-Flags). Bei uns: `Collect/BossEncounters.lua` |
| Q2 | `ENCOUNTER_STATE_CHANGED(isInProgress)`, `IsEncounterInProgress`, `IsEncounterSuppressingRelease`, `IsEncounterLimitingResurrections` | ✓ / ✓ | ✓ / ✓ / ✓ | Encounter läuft (auch nach `/reload`), Kampfauferstehung gesperrt | ForeverAuras T1 (Beschränkung neu prüfen); Fojji beim Neuladen (`RaidPacks.lua:2318`) | Doku `InstanceEncounterDocumentation.lua` |
| Q3 | Bossrahmen `boss1-5`, `INSTANCE_ENCOUNTER_ENGAGE_UNIT`, `UNIT_TARGETABLE_CHANGED` | ✓ / ✓ (ob Forever die Kürzel füllt: ?) | Existenz ✓; Name/GUID ✗ iK | Boss da/weg (Phasen, Abtauchen), Adds als Bosseinheiten | DBM: „no … boss unit … on Forever“ (`WellofSorrow.lua:10`); erkennt den Boss über beliebige Kürzel mit `UnitLevel == -1` (`Chillhowl.lua:58`); Fojji loggt `UNITS boss1 yes/no` (`RaidPacks.lua:2193-2205`) | Doku; „keine Bosseinheiten auf Forever“: **nur Addon-Kommentar** → `LT708.raid.bossUnits` |
| Q4 | `UNIT_SPELLCAST_START/CHANNEL_START/SUCCEEDED/STOP/INTERRUPTED` (Payload unit, castGUID, spellID) | ✓ / ✓ | Kürzel ✓ (laut DBM); spellID/castGUID ✗ für NPCs | **Zeitpunkt** und **Art** (Kanal oder Wirken) eines Bosszaubers, Länge über `GetTime()` von START bis SUCCEEDED; Unterbrechbarkeit | DBM-Forever: Erkennung über Kanal bzw. Zauberlänge (`Chillhowl.lua:71-77, 87-101, 107-118`); Fojji `fight.cast` (`RaidPacks.lua:2167-2190`) | Doku `UnitDocumentation.lua:4615, 4819, 4847` (`SecretWhenUnitSpellCastRestricted`); „Kürzel, Level, Feindschaft nicht geheim“: **nur Addon-Kommentar** (`Chillhowl.lua:107`) → `LT708.raid.castIdentity`. Bei uns: `Collect/BossCasts.lua` (**verliert Zeilen bei geheimer GUID**, siehe 0) |
| Q5 | `UnitCastingInfo` / `UnitChannelInfo` (startMs, endMs, notInterruptible) | ✓ / ✓ | ✗ für NPCs (Prädikat) | Zauberdauer | Fojji liest die Länge und speichert nur Lesbares (`RaidPacks.lua:2183-2188`) | Doku (`SecretWhenUnitSpellCastRestricted`). Ob auf Forever schon aK geheim: ? |
| Q6 | `UNIT_TARGET` des Bosses; `UnitName(bossXtarget)`, `UnitIsUnit(bossXtarget,"player")` | ✓ / ✓ | Event ✓; Name ✗ iK, Vergleich mit zusammengesetztem Kürzel immer ✗ | **Opfer einer gezielten Fähigkeit** (Boss dreht sich während des Wirkens zum Ziel) | DBM: Ziel während des Wirkens festhalten, nur anzeigen: `SetAlphaFromBoolean(isMe)`, `SecretShowByUnit` (`Chillhowl.lua:32-49, 79-85, 100`) | Doku (`SecretWhenUnitComparisonRestricted`: zusammengesetzte Kürzel immer geheim). **Fehlt bei uns.** |
| Q7 | `UnitLevel`, `UnitCanAttack`, `UnitClassification`, `UnitExists`, `UnitAffectingCombat` | ✓ / ✓ | ✓ / ✓ / ✓ (keine Flags) | Boss (Level −1) und Elite-Adds ohne GUID erkennen, Add-Wellen zählen | DBM `isBoss` (`Chillhowl.lua:58-60`); Fojji Ziel-Filter (`RaidPacks.lua:2173-2174`) | Doku (keine Secret-Flags) |
| Q8 | `UnitHealth`/`UnitHealthMax` (immer geheim), `UnitHealthPercent(unit, predicted, curve)` | ✓ / ✓ | Wert ✗; Prozent nur als geheimer Wert für Widgets | Phasen über HP-Schwellen. Nur anzeigbar (Kurve → Alpha/Balken), nicht entscheidbar | Battle Time AV-Bossbalken (LT-626); DBM hat `UNIT_HEALTH` nur in Nicht-Restricted-Zweigen | Doku (`SecretReturns`). Bei uns: `Collect/BossUnits.lua` |
| Q9 | `UNIT_AURA` + `C_UnitAuras.*` (Spieler, Gruppe, Boss) | ✓ / ✓ | ✓ / ✗ / ✗ iK (Payload `SecretWhenAurasRestricted`) | Debuffs auf Spielern, Bossbuffs (Raserei), Stapel | Fojji zählt nur „hidden update“ (`RaidPacks.lua:2208-2248`); DBM nutzt **keine** Aura-Logik im Restricted-Zweig, nur Töne (Q10) | Doku `UnitAuraDocumentation.lua:647`. Bei uns: `Collect/BossAuras.lua` |
| Q10 | `C_UnitAuras.AddAuraSound(trigger, {unitToken, spellID, sound…})`, Aura-Container (`CustomAuraContainerTemplate`) | ✓ / ✓ | Blizzard spielt bzw. zeigt selbst, auch iK | **„Debuff X auf dir“** als Ton oder Symbol ohne Lesen; Nameplate-Debuffs | DBM `AddAuraSoundOption` (`DBM-Core/modules/objects/BossModOptions.lua:127`, Ablauf `BossMod.lua:1505-1560`, Neuaufbau nach `ADDON_RESTRICTION_STATE_CHANGED`); Forever: MC `Geddon.lua:26-29`, `Majordomo.lua:31-32` (mit „nameplate“); BigWigs `Plugins/Sound.lua:482-500` (wartet bei aktiver Beschränkung) | Doku; Verhalten im Raid: unser LT-659/LT-663 → `LT708.raid.auraSound` |
| Q11 | `CHAT_MSG_MONSTER_YELL/EMOTE/SAY`, `CHAT_MSG_RAID_BOSS_EMOTE/WHISPER` | ✓ / ✓ | ✗ in Dungeon/Raid **auch vor dem Pull** (Lockdown) | Phasenwechsel, Aufwärm-Dialoge, Rollenspiel-Timer | BigWigs prüft `IsSecret(msg)` und vergleicht nur Lesbares (`Core/BossPrototype.lua:1412-1423`); LittleWigs_Forever Glutseher: Sprecher-Vergleich nur wenn lesbar (`Forever/BlackrockSpire/PyroguardEmberseer.lua:39-42`); DBM-Ragnaros: Rufe nur im Nicht-Restricted-Zweig (`MC/Ragnaros.lua:26-37`) | Doku `ChatInfoDocumentation.lua:1870-1982, 2259-2287`; Lockdown-Regel: Doku `SecretPredicatesDocumentation.lua`. Bei uns: `Collect/BossChat.lua` |
| Q12 | `RAID_BOSS_EMOTE` / `RAID_BOSS_WHISPER` (text, playerName, displayTime) | ✓ / ✓ | laut Doku **kein** Secret-Flag | Bildschirm-Bossmeldung („… richtet den Blick auf EUCH“) | keiner der Bossmods (grep) | Doku `ChatInfoDocumentation.lua:2763-2786`; Lesbarkeit im Raid → `LT708.raid.bossEmote`. Bei uns: `BossChat.lua` |
| Q13 | `C_EncounterTimeline` + `ENCOUNTER_TIMELINE_EVENT_ADDED/STATE_CHANGED/REMOVED/HIGHLIGHT` | Doku ✓ / ✓; Daten auf Forever vermutlich ✗ | id, source, duration, maxQueueDuration nie geheim; spellID, spellName, iconFileID, icons, severity, isApproximate ✗ während des Encounters | Retail: vollständige Timer (Track, Zustand, Pause, Restzeit, Duration-Objekt über `GetEventTimer`) | BigWigs `Plugins/Timeline.lua:299-301, 354-440` (nur `standard`), Zuordnung über Dauer und Reihenfolge `TheVoidspire/Crown.lua:235-300, 706-735`; Fehlermeldung für unerkannte Ereignisse `Core/BossPrototype.lua:594-603`; DBM `modules/EncounterEvents.lua:90-130, 256-261`, `BossMod.lua:1025-1240` (TL-Hilfen); Fojji-Recorder `RaidPacks.lua:2250-2296` (ausgeblendet) | Doku `EncounterTimelineDocumentation.lua:126-140, 456-600`; „aktiv auf Forever“: **dagegen sprechen** 1.1 und `WellofSorrow.lua:10` → `LT708.raid.timelineLive`. Bei uns: `Collect/BossTimeline.lua` |
| Q14 | `C_EncounterTimeline.AddScriptEvent({spellID, iconFileID, duration, overrideName, severity, paused})`, `Pause/Resume/Cancel/FinishScriptEvent` | ✓ / ✓ | Argumente `NotAllowed` geheim (nur Lesbares übergeben) | **eigene Timer in Blizzards Leiste** (Source = Script) | DBM Testleisten (`EncounterEvents.lua:272`); BigWigs ignoriert Script-Ereignisse (`Timeline.lua:386`) | Doku. Auf Forever ohne geladene Leisten-UI nutzlos, außer wir zeichnen selbst |
| Q15 | `ENCOUNTER_WARNING(info)` | Doku ✓ / ✓; Forever vermutlich ✗ | text, caster*, target*, iconFileID, tooltipSpellID, isDeadly, color ✗; duration, severity, should* ✓ | Retail: Blizzards Bosswarnung samt Ziel | BigWigs `Plugins/Messages.lua:870-873, 1050-1080`, `Sound.lua:392-394`, `Core/BossPrototype.lua:4440-4470` (Opfer aus Warnung); DBM `modules/EncounterEvents.lua:26-61`, `objects/Announce.lua:707, 1009` | Doku `EncounterWarningsDocumentation.lua:136-167`; Forever → `LT708.raid.timelineLive` |
| Q16 | `COMBAT_LOG_EVENT_UNFILTERED` + `GetCurrentEventInfo` | ✗ / ✗ (Retail: Anmelden wirft einen Fehler) | – | (früher alles) | BigWigs `isModern`-Sperren (`BossPrototype.lua:1519, 1552, 1605, 1852`); DBM `IsRestricted` (`DBM-Core.lua:2146-2151`) | Doku `CombatLogSecureDocumentation.lua` (SecureOnly), Wiki 12.0.0; bei uns `LT267.combatlog.api` |
| Q17 | `C_DamageMeter` (Sitzungen, DamageTaken je Zauber und Quelle, Tode) | ✓ / ✓ | ✓ / ✗ / ✓ nach dem Kampf | **Zauber-IDs der Bossfähigkeiten**, die Schaden machen (deadly/avoidable), Todesursachen, nach jedem Versuch | keiner der Bossmods | Doku `DamageMeterDocumentation.lua` (`SecretWhenInCombat`). Bei uns: `Collect/DamageMeter.lua` (LT-286, je Instanz zusammengefasst) |
| Q18 | Nameplates `NAME_PLATE_UNIT_ADDED/REMOVED` | ✓ / ✓ | Kürzel ✓, GUID/Name ✗ iK | Add-Wellen, Zauberwerke | DBM-Forever „nameplate“-Aura-Töne (`Geddon.lua:28`); ForeverAuras Nameplate-Container | Doku `NamePlateManagerDocumentation.lua:120`. Bei uns: `BossUnits.lua` (verwirft bei geheimer GUID) |
| Q19 | `C_ChatInfo.SendAddonMessage` / `CHAT_MSG_ADDON(_LOGGED)` | ✓ / ✓ | im Raid unter Lockdown evtl. ✗ (Ergebnis 11) | Gruppen-Sync (Pull-Timer, gemeinsame Phasen, Zuweisungen) | Fojji `/break` über `CHAT_MSG_ADDON_LOGGED` mit Secret-Abbruch (`FojjiCore/Forever/Timers.lua:20-31`), `/pull` über `SlashCmdList.COUNTDOWN` (Blizzard-Countdown); DBM/BigWigs-Comms | Doku `ChatInfoDocumentation.lua:516`, `ChatConstantsDocumentation.lua:165` → `LT708.raid.addonComms` |
| Q20 | `C_RestrictedActions.IsAddOnRestrictionActive(type)`, `ADDON_RESTRICTION_STATE_CHANGED`, `C_ChatInfo.InChatMessagingLockdown`, `C_Secrets.Should*BeSecret` | ✓ / ✓ | ✓ | **wann** welche Sperre gilt (Kampf, Encounter, Karte, Chat) | DBM `coTankRestricted` (`BossMod.lua:1510-1520`); BigWigs `IsAuraSoundRestrictionsActive` (`Sound.lua:486`); ForeverAuras T1 | Doku `RestrictedActionsDocumentation.lua:99`, `SecretPredicateAPIDocumentation.lua` |
| Q21 | `C_EncounterJournal` (Encounter je Karte, Abschnitte mit `spellID`) | ✓ / ✓ (UI lädt auch auf Forever) | ✓ aK | statische Fähigkeitenliste je Boss (Namen, Zauber-IDs) | Fojji `GetEncountersOnMap` (`FojjiCore_RaidTools/Assignments.lua:117-119`) | Doku `EncounterJournalDocumentation.lua:59, 138, 386`; Inhalt für Forever-Raids: ? (wir haben ForeverDungeonJournal-Daten, LT-Import) |
| Q22 | Blizzard-Countdown `C_PartyInfo.DoCountdown` / `START_PLAYER_COUNTDOWN` | ✓ / ✓ | Event unter Lockdown ✗ | Pull-Timer für alle | Fojji `/pull` (`FojjiCore/Forever/Timers.lua:39-58`), DBM meldet das Event an (`DBM-Core.lua:2143`) | Doku `WorldStateInfoDocumentation.lua:30` |

---

## 3. Was BigWigs, DBM und Fojji daraus machen

### 3.1 Retail (Midnight)
- **Timer:** nur aus der Bossleiste (Q13). BigWigs-Modus „enhanced“: Ein Modul mit `UseCustomTimers(true)` übernimmt alle Ereignisse und benennt sie über die nie geheime `duration` (gerundet), einen Zähler je Dauer und die Phase. Phasen erkennt es an Lücken zwischen Ereignissen bzw. am Intermissions-Ereignis (`Crown.lua:235-300`). Blizzards eigene Leiste und Warnungen werden versteckt (`Timeline.lua:317-333`: CVars `encounterTimelineEnabled`, `encounterWarningsEnabled`). DBM hat dafür eigene TL-Hilfen (`TLStart`, `TLTrackActiveEvent`, Batch-Erkennung; `BossMod.lua:1025-1240`) und blendet Blizzards Leiste über Alpha 0 aus (`DBM-Core.lua:1763-1768`).
- **Warnungen und Ziele:** aus `ENCOUNTER_WARNING` (Q15). Das geheime Ziel geht nur an die Anzeige (Klassenfarbe über `GetPlayerInfoByGUID`).
- **Debuffs:** nur Töne über `AddAuraSound` (Q10). Private-Aura-Töne sind bei BigWigs veraltet (`BossPrototype.lua:464-473` gibt `false` zurück).
- **Abgeschaltet:** Kampflog, `UNIT_DIED`, Engage-Mob-Erkennung über GUID, Raidmarker setzen (`BossPrototype.lua:1519, 1552, 1605, 4946-4973`).

### 3.2 Forever
- **Keine Timeline, kein Kampflog** (siehe 0). BigWigs lädt auf Forever den modernen Prototyp (`Core/BigWigs_Core.toc`: `BossPrototype.lua [ExcludeLoadGameType vanilla, tbc, wrath]`), aber weder Timeline noch Nameplates noch Proximity (`Plugins/BigWigs_Plugins.toc:46-60`).
- **DBM-Forever-Muster** (`BarrowDeeps/Chillhowl.lua`, `WellofSorrow.lua`):
  - feste Uhr ab `ENCOUNTER_START` (`OnLimitedCombatStart`, Abstände aus mehreren Pulls gemessen);
  - Neu-Synchronisieren am einzigen Kanal des Bosses (`UNIT_SPELLCAST_CHANNEL_START` + `isBoss` + AntiSpam, weil dasselbe Wirken über Nameplate, target und targettarget mehrfach ankommt);
  - Erkennen einer Fähigkeit über die gemessene Wirkzeit START → SUCCEEDED;
  - Opfer aus `UNIT_TARGET`.
  - Sounds hängen nie an einem geheimen Wert (Kommentar `Chillhowl.lua:32`).
  - Fähigkeiten ohne festen Takt bekommen keinen Timer (`WellofSorrow.lua:11-12`).
- **MC/BWL auf Forever:** nur `AddAuraSoundOption` im `IsRestricted()`-Zweig, die alten Kampflog-Timer stehen im `else`-Zweig für Era.
- **Fojji Core:** RaidTools ist ein Rahmen für „Raid Packs“ (Mechanik-Alarme aus Paketen, Zuweisungen, CD-Pläne) und hängt an ForeverAuras/WeakAuras (`RaidPacks.lua:1-4`). Die Bossdaten kommen aus Paketen, nicht aus dem Addon. Der **Timeline-Recorder** (`RaidPacks.lua:2022-2420`) zeichnet in Raids genau unsere Quellen auf: Bossleisten-Events samt `C_EventUtils.IsEventValid`, Boss-Zauber, `INSTANCE_ENCOUNTER_ENGAGE_UNIT`, `UNIT_TARGETABLE_CHANGED`, Rufe, `ENCOUNTER_WARNING`, Spieler-Debuffs, Schnappschuss nach 5 s. Er ist in der ausgelieferten Version ausgeblendet; in unseren SavedVariables liegen keine `timelineLogs`. Das passt dazu, dass die Bossleiste auf Forever leer ist, beweist es aber nicht.
- **ForeverAuras:** keine eigene Encounter-Logik, nur die Brücke zu DBM- und BigWigs-Callbacks (`ForeverAuras/BossMods.lua:37-350`).

---

## 4. Empfehlungen

### 4.1 Was für Forever-Bosshelfer bleibt
1. **Uhr ab `ENCOUNTER_START`** plus selbst gemessene Abstände (aus unserem Mitschnitt, mehrere Pulls je Boss; min/max je Fähigkeit wie DBMs „Var“-Timer).
2. **Neu-Synchronisieren** an Boss-Zaubern, erkannt über Kanal oder Wirken und Wirkzeit sowie Level −1 bzw. Elite, nicht über Zauber-ID oder NPC-ID.
3. **„Auf dir“** über `AddAuraSound` und Aura-Container mit Debuff-IDs. Die IDs liefern `C_DamageMeter` nach dem Kampf (Q17), unsere Mechanikdaten und das Encounter-Journal.
4. **Opfer anzeigen** über `UNIT_TARGET` + `SetAlphaFromBoolean`/`SetText` mit dem geheimen Namen, ohne Ton.
5. **Phasen**: `UNIT_TARGETABLE_CHANGED`, `INSTANCE_ENCOUNTER_ENGAGE_UNIT`, falls Forever Bosseinheiten füllt; `RAID_BOSS_EMOTE`, falls lesbar; HP-Schwellen nur als Anzeige.
6. **Gruppen-Sync** nur außerhalb des Lockdowns. Im Raid zuerst mit `LT708.raid.addonComms` prüfen.

### 4.2 Mitschnitt heute Abend (Delta zu den vorhandenen `Collect/Boss*.lua`, LT-708)
1. **Pflicht, sonst fehlen die Kerndaten:** `BossCasts.lua:37-43` und `BossUnits.lua:23-27` dürfen bei geheimer GUID nicht abbrechen. Die Zeile trotzdem schreiben, mit `unit`, `level = UnitLevel(unit)`, `class = UnitClassification(unit)`, `hostile = UnitCanAttack`, Ereignisart und `dt`. Doppelte Wirkungen ohne lesbare castGUID über (Ereignisart, Zeitfenster ~1 s) zusammenfassen statt über die GUID. Zusätzlich die gemessene Wirkzeit START→SUCCEEDED/STOP als `castTime` auf der Abschlusszeile.
2. **`UNIT_TARGET`** für `boss1-5`, `target`, `focus` und `nameplateN` mit Level −1 während eines Wirkens: Zeile `target` mit `unit`, `dt`, `exists = UnitExists(unit.."target")`. Den Namen nur, wenn lesbar; sonst `secrets.targetName`.
3. **Schnappschuss je Versuch** (bei `ENCOUNTER_START`, nach 5 s und bei `ENCOUNTER_END`):
   - Feature-Schalter: `C_EncounterTimeline.IsFeatureAvailable/IsFeatureEnabled`, `C_EncounterWarnings.IsFeatureAvailable/IsFeatureEnabled`, `C_InstanceEncounter.ShouldShowTimelineForEncounter`, `C_EncounterTimeline.HasAnyEvents`, `#GetEventList()`;
   - `C_EventUtils.IsEventValid` für `ENCOUNTER_TIMELINE_EVENT_ADDED` und `ENCOUNTER_WARNING`;
   - Beschränkungen: `C_RestrictedActions.IsAddOnRestrictionActive(0..5)`, `C_ChatInfo.InChatMessagingLockdown()`;
   - `C_Secrets.ShouldUnitSpellCastingBeSecret("boss1"/"target")`, `ShouldUnitIdentityBeSecret`, `ShouldAurasBeSecret()`;
   - `C_CombatLog.IsCombatLogRestricted()`, `UnitExists("boss1".."boss5")`.
4. **`ADDON_RESTRICTION_STATE_CHANGED(type, state)`** als Zeile mit `dt`. Dann wissen wir, wann im Versuch welche Sperre greift.
5. **Damage Meter je Versuch:** nach `ENCOUNTER_END` bzw. Kampfende die Sitzung dem Versuch zuordnen (encounterID): DamageTaken-Zauber mit Quelle, deadly/avoidable, Tode. `Collect/DamageMeter.lua` fasst bisher nur je Instanz zusammen.
6. **`ENCOUNTER_END.encounterUnitStatus`** (Liste der Bosseinheiten mit Status) in die Endzeile, falls nicht schon drin (`BossEncounters.lua`).
7. Vorhandenes beibehalten: `BossChat.lua` (getrennte Lesbarkeit von `RAID_BOSS_EMOTE` vs. `CHAT_MSG_*` sichtbar machen), `BossTimeline.lua` (liefert den Beweis „leer“ oder „voll“), `BossDeaths.lua`, `BossAuras.lua` (zählt geheime Updates).
8. Kommentar korrigieren (kein Codezwang heute): `BossCombatLog.lua` läuft nur auf Era. `BossTimeline.lua` „neu auf Forever, beste Vorlage“ → „auf Forever ungeprüft“.

### 4.3 Vorgeschlagene Debug-Checks (`LevelTimer_DataExtractor/Debug/DebugChecks.lua`, in `CHECKS` der Szenarien `debug_checks`, `era_debug_checks`, `forever_debug_checks`)

| Name | Frage | Erwartung / Entscheidung |
|---|---|---|
| `LT708.raid.timelineLive` | Füllt Forever die Bossleiste und Boss-Warnungen? Feature-Schalter, `IsEventValid`, Anzahl `ENCOUNTER_TIMELINE_EVENT_ADDED`/`ENCOUNTER_WARNING` je Versuch | Vermutlich 0 bzw. `false` → Bossleiste als Forever-Quelle streichen |
| `LT708.raid.restrictions` | Welche `AddOnRestrictionType` sind vor dem Pull, im Trash-Kampf und im Encounter aktiv? Lockdown im Raid auch außerhalb des Kampfs? | Bestimmt, ob Rufe vor dem Pull lesbar sind und ob Comms gehen |
| `LT708.raid.castIdentity` | Boss-Zauber im Kampf: sind Kürzel, spellID, castGUID, `UnitGUID`, `UnitCastingInfo`-Zeiten lesbar? Sind `UnitLevel`/`UnitCanAttack`/`UnitClassification` lesbar? Auch außerhalb des Kampfs (Pull-Wirken) | DBM-Behauptung `Chillhowl.lua:107` bestätigen. Wenn lesbar: Zauber-IDs direkt nutzen |
| `LT708.raid.bossUnits` | Existiert `boss1` bei `ENCOUNTER_START` auf Forever? Feuern `INSTANCE_ENCOUNTER_ENGAGE_UNIT` und `UNIT_TARGETABLE_CHANGED`? | DBM sagt nein (`WellofSorrow.lua:10`) |
| `LT708.raid.bossEmote` | Ist `RAID_BOSS_EMOTE.text` im Raid lesbar (kein Secret-Flag), während `CHAT_MSG_RAID_BOSS_EMOTE` geheim ist? | Wenn ja: Phasen- und Zielmeldungen als Quelle |
| `LT708.raid.targetSwap` | Feuert `UNIT_TARGET` für Boss-Kürzel im Kampf? Ist `UnitExists("boss1target")` lesbar, ist `UnitIsUnit("boss1target","player")` geheim? | Grundlage für „Opfer anzeigen“ |
| `LT708.raid.addonComms` | Ergebnis von `C_ChatInfo.SendAddonMessage` (RAID/PARTY) im Raid außerhalb und innerhalb des Kampfs | 0 = Erfolg, 11 = Lockdown → Sync nur außerhalb |
| `LT708.raid.auraSound` | Spielt `C_UnitAuras.AddAuraSound` für einen Boss-Debuff auf dem Spieler im Encounter? Lässt er sich unter Beschränkung registrieren? | DBM/BigWigs registrieren nur ohne Beschränkung → bei uns ebenso vor dem Pull registrieren |

Manuelle Schritte für `/lte todo` (`Debug/CheckListData.lua`): beim LT-708-Eintrag ergänzen: vor dem Pull `/lte check LT708.raid.restrictions`, nach jedem Boss `LT708.raid.timelineLive`, `castIdentity`, `bossUnits`, `targetSwap`; einmal im Raid `addonComms`.

### 4.4 Skizze: Datenfluss unseres Bosshelfers
1. **Mitschnitt** (Extraktor, mehrere Pulls je Boss) → `make debuglog`/Werkzeug wertet je encounterID aus: Liste „Fähigkeit = (Erkennungsmerkmal: Kanal/Wirken + Wirkzeitfenster + Reihenfolge), Abstände min/max ab Pull bzw. ab letzter Erkennung, Phasenmarker“. Zauber-IDs und Namen kommen aus dem Damage Meter nach dem Kampf, aus Mechanikdaten und dem Encounter-Journal (alles außerhalb des Kampfs lesbar).
2. **Daten** als eigene Lua-Tabelle je Boss (selbst gemessen, Quelle in `sources.md` vermerken), Hinweis „ungeprüft“, solange zu wenige Pulls vorliegen (Forever-Fokus).
3. **Laufzeit**: `ENCOUNTER_START` startet die Uhr. Ein `UNIT_SPELLCAST_*`-Erkennungsmerkmal synchronisiert neu (AntiSpam über Kürzel-Dubletten). Anzeige als Balken mit `StatusBar:SetTimerDuration`/eigenem Countdown. `UNIT_TARGET` zeigt das Opfer nur an. `AddAuraSound` und Aura-Container übernehmen „auf dir“. Alle Entscheidungen fallen nur auf lesbaren Werten (Zeit, Kürzel, Level, Ereignisart).
4. **Retail** (falls je gewünscht): zuerst die Bossleiste (Q13) mit Zuordnung über Dauer, dann dieselben Bausteine.
5. Battle Time: Schlachtfeld-Bosse (AV) folgen demselben Muster. Die vorhandenen HP-Balken (LT-626) bleiben reine Anzeige.

---

## 5. Offene Punkte
- Ob `SecretWhenUnitSpellCastRestricted` auf Forever schon außerhalb des Kampfs greift (Doku: „not the player or their pet“, ohne Kampfbedingung): `LT708.raid.castIdentity`.
- Ob Forever-Encounter überhaupt Encounter-Events (Zeitleiste) serverseitig haben: `LT708.raid.timelineLive`.
- Blizzards Verbraucher-Code der Bossleiste (`Blizzard_EncounterTimeline/*.lua`) habe ich nicht gelesen. Für Retail wäre er die Referenz für Track-Logik und Duration-Objekte.
