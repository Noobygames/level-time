# Alarmtöne für Cooldown Time: Quellen, Lizenzen und Vorschlagsliste

Stand: 2026-12-10. Untersucht: ForeverAuras (Klon `--depth 1`, gleicher Stand wie in `foreverauras.md`), WeakAuras2 Retail (nur Verzeichnislisten und `.pkgmeta` über die GitHub-API), LibSharedMedia-3.0 (WowAce-Projektseite und API-Doku), SharedMedia und SharedMedia_Causese (CurseForge-Seiten), Blizzards UI-Code `.cache/wow-ui-source/{forever,live,classic_era}/Interface` und die Community-Listfile `wowdev/wow-listfile` (Release `202612100259`, `community-listfile-withcapitals.csv`, einmal geladen, nur `sound/`-Zeilen behalten: 289 765 Einträge).
Nur gelesen. Kein Fremdcode ausgeführt oder übernommen.

**Was „geprüft“ heißt** (Spalten in Abschnitt 5):
- **Listfile**: Datei-ID und Dateiname stehen so in der Community-Listfile. Das sagt, *welche* Datei hinter der ID steckt, aber nicht, ob der Forever-Client sie mitliefert. Die Listfile deckt alle Builds ab.
- **Forever**: Die Datei liegt im Forever-Client. Das ist für keine ID geprüft. Heuristik: IDs unter ~600 000 sind Dateien aus Classic bis WotLK. Für viele gibt es in der Listfile zusätzlich `.meta`-Einträge um 2 305 000 (Classic-1.13-Bau), etwa für `PVPEnterQueue`, `FizzleHolyA`. IDs über 600 000 (ab MoP) sind riskanter. Klärt Prüfung `LT<n>.sounds.fileIds`.

---

## 0. Kurz

- **Bug bei uns (sofort):** Zwei der drei Töne in `CooldownTime/UI/AlertEffects.lua` (`SOUNDS`) haben falsche Datei-IDs:
  - `567481` ist laut Listfile `Sound/INTERFACE/iUiInterfaceButtonA.ogg` (ein Knopfklick), nicht `RaidWarning.ogg`. Richtig wäre **567397**.
  - `567478` ist `Sound/INTERFACE/levelup2.ogg`, nicht `ReadyCheck.ogg`. Richtig wäre **567409**.
  - `567399` = `AlarmClockWarning2.ogg` stimmt.
  - Betroffen sind auch der Standard `soundFile = 567481` in `CooldownTime/Core/Database.lua:16` und die Konstanten in `tests/era_cooldowntime_sounds_test.lua:11` und `tests/forever_cooldowntime_sounds_test.lua:12`.
  - Die bestehende Prüfung `LT666.sound.fileIds` (`LevelTimer_DataExtractor/Debug/DebugChecks.lua:2263`) findet das nicht: `willPlay` ist für *jede* gültige Datei wahr. Hier hilft nur Hinhören oder die Listfile.
- **`C_UnitAuras.AddAuraSound` nimmt nur Dateien, keine SOUNDKIT-IDs:** `UnitAuraSoundInfo` hat `soundFileName` (Pfad) oder `soundFileID` (Forever-Doku `UnitConstantsDocumentation.lua:43-53`, ebenso in Live). Die Wiedergabe stoppt nach 5 s, `throttleSeconds` darf 0 bis 5 s sein. Für den Kampfpfad brauchen wir also Datei-IDs oder Addon-Pfade. SOUNDKIT geht nur über `PlaySound` außerhalb des Kampfs.
- **Bestes Fundament:** die rund 40 Blizzard-Datei-IDs aus Abschnitt 5. Wir bündeln nichts, sie sind lizenzfrei nutzbar (Spielinhalt), funktionieren mit `AddAuraSound` und in beiden Clients (Forever noch zu prüfen).
- **ForeverAuras/WeakAuras-Audio ist für uns tabu:** 106 gebündelte Dateien, nur ein Teil hat Lizenzangaben, davon einige NonCommercial/Sampling Plus. Für die 42 PowerAuras-Dateien und die 25 „Voice:“-Dateien gibt es keine Angaben.
- **LibSharedMedia nur zur Laufzeit, optional:** über `LibStub("LibSharedMedia-3.0", true)` lesen, was andere Addons registriert haben. Nicht einbetten: WowAce nennt die Lizenz „All Rights Reserved“.
- **Eigenes Paket** (synthetisierte Töne unter Apache-2.0) ist machbar und klein (~10-30 KB je Ton). Auf dem Rechner fehlt aber ein Encoder (kein ffmpeg/oggenc/sox). Für „Stimme“-Töne ist es der einzige saubere Weg.

---

## 1. ForeverAuras (und WeakAuras Retail)

**Wie die Liste entsteht.** `ForeverAuras/Types.lua:3183-3290` registriert alle Töne bei LibSharedMedia: `Register("sound", "<Name>", <Pfad oder Datei-ID>)`. Der lokale Wrapper `Register` (Zeile 20) ruft `pcall(LSM.Register, LSM, ...)`, damit eine fremde LSM-Kopie das Laden nicht abbricht. Danach baut `Private.sound_types` die Auswahlliste aus `LSM:HashTable("sound")` (Schlüssel → Pfad) und hält sie über den Callback `LibSharedMedia_Registered` aktuell (Zeilen 3290-3312). Dazu kommen drei Sondereinträge: `" custom"` (freier Pfad/ID), `" KitID"` (SOUNDKIT-Nummer) und `" Fojji"` (Sprachaufnahmen aus dem Addon FojjiCore).

**Umfang.** 107 `Register("sound", …)`-Aufrufe:

| Gruppe | Anzahl | Ablage | Herkunft/Lizenz laut `Media/Provided by.txt` |
|---|---|---|---|
| Effekte (Air Horn, Temple Bell, Warning Siren, Tiere …) | 39 | `Media/Sounds/*.ogg` (2 × `.mp3`) | 24 benannt: CC-BY 3.0 (Mike Koenig u. a., soundbible.com), Sampling Plus 1.0 (u. a. BikeHorn, SquishFart), 1 × CC0 (HeartbeatSingle). Rest „freesound.org, siehe Commits“, also nicht im Paket dokumentiert. |
| „Voice: …“ (Adds, Boss, Left, Right, Spread, Stack, Taunt, Raidmarker …) | 25 | `Media/Sounds/*.ogg` | keine Angabe |
| PowerAuras-Altbestand (Aggro, Chimes, Sonar, Thunder, Wilhelm Scream …) | 42 | `PowerAurasMedia/Sounds/*.ogg` | keine Angabe, kein Lizenztext |
| Blizzard-Datei-ID | 1 | `554003` (Lichkönig) | Spielinhalt |

Größe: `Media/Sounds` 1,9 MB (64 Dateien), `PowerAurasMedia/Sounds` 1,2 MB (42 Dateien), also im Schnitt ~30 KB je Datei.
Lizenztexte im Paket: `Creative Commons - Attribution 3.0.txt`, `… Attribution-NonCommercial 3.0.txt`, `… CC0 1.0.txt`, `… Sampling Plus 1.0.txt`. Das Addon selbst steht unter GPL-2.

**Abspielen.**
- Ohne Sperre spielt `RegionTypes/RegionPrototype.lua:222-245` `PlaySoundFile(path|id, channel)`; bei `" KitID"` `PlaySound(kitID, channel)`. Alles läuft in `pcall`, der Handle wird zum Stoppen gemerkt.
- Für Modern-Auren registriert `BlizzardAuraDisplay.lua:1279-1350` je Einheit und Spell-ID `C_UnitAuras.AddAuraSound(Enum.UnitAuraSoundTrigger[Added|Removed|ApplicationsIncreased], {unitToken, spellID, soundFileName = <string>, soundFileID = <number>, outputChannel})`.
  - Strings gehen nach `soundFileName`, Zahlen nach `soundFileID`.
  - **`" KitID"` ist dort ausgeschlossen** (`elseif action.sound ~= " KitID"`). Das bestätigt: SOUNDKIT geht nicht über AddAuraSound.
  - Addon-Pfade (`Interface\AddOns\ForeverAuras\Media\Sounds\…`) werden so registriert, laut FA erfolgreich (siehe Prüfung `LT<n>.sounds.addonPath`).
- Kanal: `"Master"` als Standard, Auswahl Master/SFX/Music/Ambience/Dialog (`SoundChannel()`, Zeile 1182).

**WeakAuras Retail.** Nicht geklont. Über die GitHub-API: `WeakAuras/Media/Sounds` enthält 64 Einträge, `WeakAuras/PowerAurasMedia/Sounds` 42 Einträge, dieselben Zahlen wie bei FA. LSM wird über `.pkgmeta` als External eingebunden. Die Registrierung in `Types.lua` ist nach der Fork-Herkunft gleich (abgeleitet, nicht einzeln verglichen). Für uns gelten also dieselben Lizenzbedenken.

**Folgerung.** Wir übernehmen keine Audiodatei. Rein rechtlich wären nur CC0 (1 Datei) und CC-BY 3.0 mit Namensnennung verträglich mit Apache-2.0. NonCommercial und Sampling Plus 1.0 (eingestellt, mit Nutzungsbeschränkungen) sind es nicht. Undokumentierte Dateien gehen gar nicht. Den Aufwand, die Originale samt Lizenz einzeln zu sichern, lohnt es nicht gegenüber eigenen Tönen.

## 2. LibSharedMedia-3.0 und SharedMedia-Pakete

**API** (WowAce, Seite „API Documentation“):
- `LSM:Register(mediatype, key, data [, langmask])` gibt `false` zurück, wenn der Schlüssel schon belegt ist.
- `LSM:Fetch(mediatype, key [, noDefault])`, `LSM:IsValid(mediatype [, key])`.
- `LSM:HashTable(mediatype)`: Tabelle zum Iterieren (FA nutzt sie als Schlüssel → Daten).
- `LSM:List(mediatype)`: sortierte Schlüssel.
- `GetGlobal`/`SetGlobal`, `GetDefault`/`SetDefault`.
- Callbacks: `LibSharedMedia_Registered` (name, mediatype, key) und `LibSharedMedia_SetGlobal`.
- Einziger eingebauter Ton: `None` → `Interface\Quiet.ogg`.

**Wie wir es nutzen würden** (Skizze, kein Code übernommen):
1. In der `.toc` `## OptionalDeps: LibSharedMedia-3.0`, damit eine eigenständig installierte LSM zuerst lädt.
2. Zur Laufzeit `local LSM = LibStub and LibStub("LibSharedMedia-3.0", true)`. Fehlt es, bleibt die eigene Liste.
3. Auswahl = eigene Liste + `LSM:List("sound")` (ohne `None`). Gespeichert wird der LSM-*Schlüssel*, beim Abspielen löst ihn `LSM:Fetch("sound", key, true)` auf. Später geladene Pakete kommen über `LSM.RegisterCallback(obj, "LibSharedMedia_Registered", fn)`.
4. **Achtung:** LSM-Daten sind meist Pfad-Strings. Unsere Aufrufe `AuraAlerts.lua:102` und `AuraSounds.lua:128` setzen heute nur `soundFileID`. Für Strings muss `soundFileName` gesetzt werden (wie FA: Typ prüfen).
5. Optional können wir unsere eigenen Töne (Abschnitt 4) bei LSM anmelden, wenn LSM da ist. Dann sehen WeakAuras/ForeverAuras-Nutzer sie auch.

**Lizenz.**
- LibSharedMedia-3.0: WowAce nennt „All Rights Reserved“. Eine LGPL-Angabe ließ sich nicht belegen.
- Folgerung: **nicht einbetten**, nur nutzen, wenn ein anderes Addon es mitbringt. Das ist praktisch immer der Fall, wenn der Spieler Soundpakete nutzt, denn die bringen LSM selbst mit. Laufzeitnutzung ohne Weitergabe berührt unsere Apache-2.0-Lizenz nicht.
- **SharedMedia** (CurseForge): „All Rights Reserved“, Flavors Retail, **Forever**, MoP Classic, Classic u. a. Laut Seite fügt es vor allem Schriften, Balken und Rahmen ein. Ob es Töne enthält, sagt die Seite nicht.
- **SharedMedia_Causese**: GPLv3, Töne „für Raid/Dungeon“, laut Seite **nur Retail**. Zur Laufzeit nutzbar, aber nicht bündelbar (GPLv3 in Apache-2.0-Paket).
- Weitere „sound pack“-Addons nicht einzeln untersucht. Für alle gilt: nur über LSM zur Laufzeit, nie Dateien kopieren.

## 3. Blizzard-Töne ohne Bündeln

**SOUNDKIT.** Forever lädt die Mainline-Konstanten (`Blizzard_SharedXML/Mainline/SoundKitConstants.lua`, 999 Zeilen, gleiche Datei wie Live). Classic Era hat eigene Dateien (`Vanilla/`, `TBC/`, `Wrath/`). Brauchbare Kits für Warnungen, alle in Forever vorhanden:

| Konstante | Kit-ID |
|---|---|
| `RAID_WARNING` | 8959 |
| `READY_CHECK` | 8960 |
| `RAID_BOSS_EMOTE_WARNING` | 12197 |
| `ALARM_CLOCK_WARNING_1/2/3` | 18871 / 12867 / 12889 |
| `PVP_ENTER_QUEUE` / `PVP_THROUGH_QUEUE` | 8458 / 8459 |
| `IG_PVP_UPDATE` | 4574 |
| `MAP_PING` | 3175 |
| `TELL_MESSAGE` | 3081 |
| `GM_CHAT_WARNING` | 15273 |
| `LFG_ROLE_CHECK` / `LFG_DENIED` | 17317 / 17341 |
| `UI_BATTLEGROUND_COUNTDOWN_TIMER` / `_FINISHED` | 25477 / 25478 |
| `UI_RAID_BOSS_WHISPER_WARNING` | 37666 |
| `UI_COUNTDOWN_TIMER` / `_FINISHED` | 158565 / 158566 |

Ob ein Kit in Forever auch Daten hat, steht nicht in der Konstantendatei. Level Time nutzt `PlaySound(SOUNDKIT.RAID_WARNING)` bereits (`UI/Alerts.lua:142`).
**Kits taugen nur für `PlaySound` außerhalb des Kampfs (Lua-Pfad), nicht für `AddAuraSound`.** Eine Zuordnung Kit → Datei-ID gibt es nicht in der UI-Quelle. Deshalb sind die Datei-IDs in Abschnitt 5 aus der Listfile, nicht aus den Kits abgeleitet.

**Datei-IDs.** Alle Einträge in Abschnitt 5 sind mit einem `grep` auf die Listfile belegt (Pfad = Originalname). Fast alle liegen im Bereich 55xxxx-569xxx, also Dateien aus Classic/TBC/WotLK.

## 4. Eigenes Tonpaket

- **Rechtlich** am saubersten: selbst synthetisierte Töne (Sinus/Rechteck mit Hüllkurve, Akkorde, Glocken über additive Synthese, Sirene über Frequenzrampe) sind eigenes Werk unter Apache-2.0. Kein Fremdmaterial nötig.
- **Werkzeug** analog `tools/artwork` (Go, erzeugt PNGs): ein `tools/sounds` erzeugt PCM-Samples und schreibt sie als WAV (Go-Standardbibliothek reicht dafür).
  - Für WoW braucht es `.ogg` oder `.mp3`. FA liefert beides aus, also spielt der Client beide Formate.
  - Ob WAV in aktuellen Clients geht, ist nicht belegt (offen).
  - Einen reinen Go-Vorbis-Encoder habe ich nicht geprüft. Auf diesem Rechner gibt es weder `ffmpeg` noch `oggenc` noch `sox`.
  - Möglichkeiten: (a) einmalig einen Encoder installieren (z. B. über scoop) und die `.ogg` einchecken (wie die PNGs), oder (b) einen reinen Go-MP3-Encoder suchen (nicht geprüft).
- **Größe:** 0,3-1,5 s mono, Vorbis ~q4, ergibt ~10-30 KB je Ton. 20 Töne ≈ 0,3-0,6 MB, deutlich unter FA (3,1 MB).
- **Abspielen:**
  - `PlaySoundFile("Interface\\AddOns\\CooldownTime\\Media\\Sounds\\<name>.ogg", channel)` und `AddAuraSound{ soundFileName = <derselbe Pfad> }`.
  - Neue Dateien erkennt der Client erst nach einem Neustart (wie neue `.toc`-Einträge), `/reload` reicht nicht.
  - Keine `.toc`-Änderung nötig. In `.pkgmeta` nichts ausschließen, die Dateien gehören ins Paket.
- **„Stimme“-Töne:** Blizzard hat keine neutralen Sprachansagen („Bereit“, „Weg da“). Eigene Aufnahmen in 4 Sprachen wären viel Aufwand.
  - Alternative ohne Dateien: `C_VoiceChat.SpeakText` (TTS, von FA als Aktion genutzt). Das geht aber nur über unsere Lua-Logik, nicht über `AddAuraSound`, ist also im Kampf in Forever nur eingeschränkt möglich.
  - Für den Kampf bleiben LSM-Stimmenpakete des Spielers oder ein eigenes Paket.

## Vergleich der Quellen

| Quelle | Anzahl | Qualität | Lizenz für uns | Aufwand | Im Kampf über `AddAuraSound` |
|---|---|---|---|---|---|
| Blizzard-Datei-IDs | 40+ sinnvolle (Tausende vorhanden) | gut, „klingt nach WoW“, teils lang (Glocken/Hörner > 3 s, werden bei 5 s gekappt) | frei nutzbar (Spielinhalt, nichts gebündelt) | klein: Tabelle + Texte | ja (`soundFileID`) |
| SOUNDKIT | ~1000 Konstanten | wie oben | frei | klein | **nein**, nur `PlaySound` ohne Sperre |
| LibSharedMedia (fremde Pakete) | je nach installierten Addons | sehr unterschiedlich | Laufzeitnutzung ok, LSM selbst „All Rights Reserved“ → nicht einbetten | mittel: optionale Abhängigkeit, Schlüssel speichern, Callback, `soundFileName` | ja (Pfad über `soundFileName`), offen für Forever |
| ForeverAuras/WeakAuras-Audio | 106 | gemischt, viele Spaßtöne | **nicht bündelbar** (NC/Sampling Plus/undokumentiert) | – | (ja, aber nicht für uns) |
| Eigenes Paket | beliebig, Vorschlag 10-15 | gut steuerbar, synthetisch | Apache-2.0, eigenes Werk | mittel-groß: Go-Tool + Encoder + Klangdesign | ja (`soundFileName`), offen für Forever |
| TTS (`C_VoiceChat.SpeakText`) | beliebige Texte, 4 Sprachen | Systemstimme | frei | klein | nein (Lua-Entscheidung nötig) |

## 5. Vorschlagsliste für Cooldown Time (40 Einträge)

Alle Datei-IDs per `grep` in der Listfile bestätigt (Spalte „Listfile“). „Forever“ ist bei allen offen. ⏱ = länger als ~3 s, wird von `AddAuraSound` nach 5 s abgeschnitten (ungemessen).

| # | Name DE | Name EN | Quelle | Datei-ID / Pfad | Listfile | Forever | Kategorie |
|---|---|---|---|---|---|---|---|
| 1 | Schlachtzugswarnung | Raid Warning | Blizzard | 567397 `Sound/INTERFACE/RaidWarning.ogg` | ja | offen | Warnung |
| 2 | Bosswarnung | Raid Boss Warning | Blizzard | 567394 `RaidBossWarning.ogg` | ja | offen | Warnung |
| 3 | PvP-Warnung | PvP Warning | Blizzard | 567488 `PVPWARNING.ogg` | ja | offen | Warnung |
| 4 | Aggro-Warnung | Aggro Warning | Blizzard | 567401 `Aggro_Enter_Warning_State.ogg` | ja | offen | Warnung |
| 5 | Aggro gezogen | Aggro Pulled | Blizzard | 567471 `Aggro_Pulled_Aggro.ogg` | ja | offen | Warnung |
| 6 | Wecker 1 | Alarm Clock 1 | Blizzard | 567436 `AlarmClockWarning1.ogg` | ja | offen | Warnung |
| 7 | Wecker 2 | Alarm Clock 2 | Blizzard | 567399 `AlarmClockWarning2.ogg` | ja | offen | Warnung |
| 8 | Wecker 3 | Alarm Clock 3 | Blizzard | 567458 `AlarmClockWarning3.ogg` | ja | offen | Warnung |
| 9 | GM-Warnung | GM Warning | Blizzard | 567450 `GM_ChatWarning.ogg` | ja | offen | Warnung |
| 10 | Fehler | Error | Blizzard | 567415 `Error.ogg` | ja | offen | Warnung |
| 11 | Quest gescheitert | Quest Failed | Blizzard | 567459 `igQuestFailed.ogg` | ja | offen | Warnung |
| 12 | Nebelhorn | Fog Horn | Blizzard | 567094 `Sound/DOODAD/LightHouseFogHorn.ogg` | ja | offen | Warnung ⏱ |
| 13 | Geißel-Horn | Scourge Horn | Blizzard | 567386 `Sound/EVENTS/scourge_horn.ogg` | ja | offen | Warnung ⏱ |
| 14 | Bereitschaftscheck | Ready Check | Blizzard | 567409 `ReadyCheck.ogg` | ja | offen | Bereit |
| 15 | Rollencheck | Role Check | Blizzard | 567513 `LFG_RoleCheck.ogg` | ja | offen | Bereit |
| 16 | Dungeon bereit | Dungeon Ready | Blizzard | 567465 `LFG_DungeonReady.ogg` | ja | offen | Bereit |
| 17 | Schlachtfeld bereit | Battleground Ready | Blizzard | 568011 `Sound/SPELLS/PVPThroughQueue.ogg` | ja | offen | Bereit |
| 18 | Warteschlange | Queue Joined | Blizzard | 568587 `Sound/SPELLS/PVPEnterQueue.ogg` | ja | offen | Bereit |
| 19 | Quest abgeschlossen | Quest Complete | Blizzard | 567439 `iQuestComplete.ogg` | ja | offen | Bereit |
| 20 | Auto-Quest fertig | Auto Quest Complete | Blizzard | 567476 `AutoQuestComplete.ogg` | ja | offen | Bereit |
| 21 | Stufenaufstieg | Level Up | Blizzard | 567431 `LevelUp.ogg` | ja | offen | Bereit ⏱ |
| 22 | Stufenaufstieg 2 | Level Up 2 | Blizzard | 567478 `levelup2.ogg` | ja | offen | Bereit |
| 23 | Wiederbelebung | Resurrection | Blizzard | 568667 `Sound/SPELLS/Resurrection.ogg` | ja | offen | Bereit |
| 24 | Questfortschritt | Quest Update | Blizzard | 567516 `iQuestUpdate.ogg` | ja | offen | Signal |
| 25 | Kartenping | Map Ping | Blizzard | 567416 `MapPing.ogg` | ja | offen | Signal |
| 26 | Flüstern | Whisper | Blizzard | 567421 `iTellMessage.ogg` | ja | offen | Signal |
| 27 | Battle.net-Hinweis | Battle.net Toast | Blizzard | 567402 `UI_BnetToast.ogg` | ja | offen | Signal |
| 28 | Countdown-Tick | Countdown Tick | Blizzard | 567474 `UI_BattlegroundCountdown_Timer.ogg` | ja | offen | Signal |
| 29 | Countdown-Ende | Countdown End | Blizzard | 567438 `UI_BattlegroundCountdown_End.ogg` | ja | offen | Signal |
| 30 | Flagge genommen | Flag Taken | Blizzard | 567466 `PVPFlagTakenMono.ogg` | ja | offen | Signal |
| 31 | Flagge erobert | Flag Captured | Blizzard | 567434 `PVPFlagCapturedmono.ogg` | ja | offen | Signal |
| 32 | Münzen | Coins | Blizzard | 567428 `LootCoinSmall.ogg` | ja | offen | Signal |
| 33 | Magischer Klick | Magic Click | Blizzard | 567455 `MagicClick.ogg` | ja | offen | Signal |
| 34 | Zauber verpufft | Fizzle | Blizzard | 569772 `Sound/SPELLS/Fizzle/FizzleHolyA.ogg` | ja | offen | Signal |
| 35 | Glocke (Allianz) | Bell Toll (Alliance) | Blizzard | 566564 `Sound/DOODAD/BellTollAlliance.ogg` | ja | offen | Signal ⏱ |
| 36 | Glocke (Horde) | Bell Toll (Horde) | Blizzard | 565853 `Sound/DOODAD/BellTollHorde.ogg` | ja | offen | Signal ⏱ |
| 37 | Handglocke | Hand Bell | Blizzard | 568154 `Sound/SPELLS/ShaysBell.ogg` | ja | offen | Signal |
| 38 | Gong | Gong | Blizzard | 565564 `Sound/DOODAD/G_GongTroll01.ogg` | ja | offen | Signal ⏱ |
| 39 | Zwergenhorn | Dwarf Horn | Blizzard | 566064 `Sound/DOODAD/DwarfHorn.ogg` | ja | offen | Signal ⏱ |
| 40 | Murloc | Murloc | Blizzard | 556000 `Sound/CREATURE/Murloc/mMurlocAggroOld.ogg` | ja | offen | Stimme |

Weitere geprüfte Reserve (Listfile ja): 566558 `BellTollNightElf`, 566027 `BellTollTribal`, 566719 `ZeppelinHorn`, 567420 `LFG_Denied`, 567482 `AuctionWindowOpen`. Riskanter (ab MoP, Forever-Bestand fraglich): 876098 `UI_RaidBossWhisperWarning.OGG`, 642843 `UI_Quest_ObjectiveComplete_01.OGG`.

**Eigenes Paket, zusätzlich vorgeschlagen** (Quelle „eigen“, Pfad `Interface\AddOns\CooldownTime\Media\Sounds\<datei>.ogg`, nichts davon existiert, Listfile n/a):
- Warnung: `beep_triple` (drei kurze Pieptöne), `siren_short` (Sirene 1 s), `buzzer` (tiefer Summer)
- Bereit: `chime_up` (aufsteigender Zweiklang), `chord_major` (Dur-Akkord), `ding` (heller Glockenton)
- Signal: `tick` (leiser Klick), `pop` (kurzer Plopp), `blip_high` / `blip_low` (Hoch/Tief für Stapel gewonnen/verloren)
- Stimme: keine synthetische Stimme. Hier helfen nur Aufnahmen (offen, 4 Sprachen) oder LSM-Pakete des Spielers.

## Empfehlung

1. **Sofort:** IDs in `AlertEffects.SOUNDS`, `Database.lua` (Standard) und den beiden Tests auf 567397 (Schlachtzugswarnung) und 567409 (Bereitschaftscheck) korrigieren. Gespeicherte Werte 567481/567478 per Migration umschreiben, sonst behalten bestehende Spieler den Knopfklick.
2. **Basis:** die Blizzard-Liste aus Abschnitt 5 (~40 Datei-IDs) als `SOUNDS`-Tabelle mit Kategorie. Die Auswahl in den Optionen nach Kategorie gruppieren, mit Probe-Knopf (gibt es schon: `OptionsPages.lua:160`). Nur die IDs aufnehmen, die `LT<n>.sounds.fileIds` in Forever bestätigt.
3. **Optional LSM:** `OptionalDeps: LibSharedMedia-3.0`, LSM zur Laufzeit lesen, LSM-Schlüssel speichern, für Strings `soundFileName` setzen. Nicht einbetten.
4. **Später, optional eigenes Paket:** 10-12 synthetische Töne über ein Go-Tool, eingecheckt als `.ogg`, zusätzlich bei LSM registriert, wenn LSM vorhanden ist. Zuerst die Encoder-Frage klären.
5. Keine FA/WA-Audiodateien übernehmen.

## Offene Fragen für In-Game-Prüfungen (DebugLog, Namen als Vorschlag)

- **`LT<n>.sounds.fileIds`**: `PlaySoundFile(id, "Master")` für jede ID aus Abschnitt 5 (danach `StopSound(handle)`), `willPlay` je ID in Forever und Retail. Zeigt, welche Dateien der Client hat. Welcher Ton es ist, zeigt nur das Hören (steht als Schritt in `/lte todo`). Ersetzt bzw. erweitert `LT666.sound.fileIds`.
- **`LT<n>.sounds.auraSoundFileId`**: Gibt `C_UnitAuras.AddAuraSound` mit `soundFileID` einer der neuen IDs eine `auraSoundID` zurück (Spieler-Buff, außerhalb und im Kampf)?
- **`LT<n>.sounds.addonPath`**: Nimmt `AddAuraSound` einen Addon-Pfad über `soundFileName` an (`Interface\AddOns\CooldownTime\Media\Sounds\…`), und spielt `PlaySoundFile` ihn in Forever? (Voraussetzung für das eigene Paket und LSM-Töne.)
- **`LT<n>.sounds.lsm`**: Ist `LibStub("LibSharedMedia-3.0", true)` geladen, wie viele Töne liefert `LSM:List("sound")`, und welchen Typ haben die Daten (string/number)?
- **`LT<n>.sounds.length`**: Werden lange Töne (Glocken, Hörner, `LevelUp.ogg`) bei `AddAuraSound` nach 5 s sauber gekappt? (Hörprobe, in `/lte todo`.)
- **`LT<n>.sounds.soundKit`**: Hat `PlaySound(SOUNDKIT.RAID_WARNING)` & Co. in Forever Daten (`willPlay`)? Nur für den Lua-Pfad außerhalb des Kampfs relevant.
- Nicht in-game, aber offen: Encoder für das eigene Paket (Go-Vorbis/MP3 oder einmalig ffmpeg), WAV-Unterstützung des Clients.
