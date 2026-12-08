# Fojji Core vs. Level Time / Battle Time: Analyse und Paritäts-Lücken

Stand: 2026-12-08. Untersucht: `D:\Games\World of Warcraft\_forever_\Interface\AddOns\FojjiCore*` (v4.0.94), Vergleich mit dem Repo `wow-statistics` (Abschnitte 1-5: Branch v4.0; Abschnitt 6 nachgeführt und Abschnitte 7-9 auf Branch v4.3, also nach v4.1/v4.2).
Pfadangaben: Fojji relativ zu `AddOns/`, unsere relativ zum Repo-Root. Nur gelesen, kein Fremdcode übernommen.

Methodik: FojjiCore_Battlegrounds und unser `BattleTime/` vollständig bzw. funktionsweise gelesen. FojjiCore (Kern) und die übrigen Module über `.toc`, Dateiköpfe, Funktionsübersichten und gezielte Ausschnitte. Nicht vollständig gelesen: `FojjiCore/Options.lua` (4577 Zeilen), `QoL.lua`, `Guild.lua`, `DungeonJournal/Journal.lua` und `Kit.lua`, die Interna von Professions und RaidTools sowie die großen Datendateien.

---

## 1. Architektur

### 1.1 Aufbau von Kern und Modulen

| Thema | Fojji Core | Wir (LevelTimer_Core / Level Time / Battle Time) |
|---|---|---|
| Kern-Addon | `FojjiCore` mit 7 `.toc` (eine Datei mit vielen Interface-Werten, dazu `_Vanilla/_TBC/_Wrath/_Cata/_Mists/_Camelot`). Die Camelot-.toc (Forever, `AllowLoadGameType: camelot`) **tauscht Dateien aus** (`Forever\Backend.lua`, `Forever\Scripts/Spec/Sync/Timers.lua` statt der Root-Versionen). Es gibt keine Laufzeit-Weiche. | `LevelTimer_Core`. Jedes Modul wird per `LevelTimerCore.Define/Embed` je Verbraucher-Addon eingebettet. Es gibt eine `.toc` mit vier Interface-Werten, die Laufzeit-Weichen stecken in `Client.lua`. |
| Module | Schwester-Addons mit `Dependencies: FojjiCore` (nicht LoadOnDemand). Kein Registrierungs-API: sie lesen den Global `FojjiCoreNS`, brechen ohne `Addon.UIKit`/`IsForever` ab (`FojjiCore_Battlegrounds/Init.lua:1-2`) und legen `Addon.CreateXxxPage` an. `Options.lua` fragt diese Namen aus einer **fest verdrahteten Liste** ab (`FojjiCore/Options.lua:2220-2257, 2288-2351`). Jeder Seitenaufbau läuft in `pcall` mit einem "Kit" aus Buildern. | Battle Time läuft gehostet in Level Time (`ns.HOSTED`, `LevelTimerAPI`) oder allein mit eingebettetem Core. Die Historien-Tabellen werden in Level Time registriert (`BattleTime/UI/BattlegroundHistoryTables.lua`). Unser Weg ist sauberer als Fojjis Namensliste. |
| Versionsschutz | Jedes Modul vergleicht seine `Version`-Metadaten mit der des Kerns. Bei Abweichung kommt **eine** Chatwarnung ("ganzes Zip neu installieren") und das Modul bleibt aus (`FojjiCore_Battlegrounds/Init.lua:4-20`). | Core-API-Versionsprüfung seit LT-613 (Commit 6adaff24/3aaf39a7): bei veraltetem Core bleiben die Addons still. **Fojji sagt dem Spieler zusätzlich, was zu tun ist.** |
| SavedVariables | Genau **eine** Variable `FojjiCoreDB` (accountweit). Alle Module schreiben in Unterschlüssel (`FojjiCoreDB.battlegrounds`, `.dungeonJournal` …), Charakterdaten unter `"Name-Realm"`. Module deklarieren selbst keine SV. | `LevelTimerDB`, `LevelTimerStatsDB`, `BattleTimeDB` mit Übernahme (`BattleTime/Core/Handover.lua`). Schema-Migrationen versioniert (`Database.CHARACTER_SCHEMA_VERSION`). |
| Migrationen | `optionsRevision`-Schritte in `ADDON_LOADED` (`FojjiCore/Options.lua:4521-4560`). | Gleichwertig (`characterMigrations[v]`). |
| Profile | Benannte Profile **nur für Einstellungen**. Positionen, Zustände und Logs fallen über eine SKIP-Liste und Schlüssel-Suffix-Muster heraus (`FojjiCore/Profile.lua:30-44`). Profilwahl je Charakter (`profileChars`). Export/Import mit eigenem Serializer, Base64, HEAD-Marke und Prüfung auf Beschädigung (`Profile.lua:103-216`). API: List/New/Rename/Delete/Switch/CopyFrom/Export/Import (`:356-495`). | Profile-Unterseite vorhanden (`UI/Options/Profiles.lua`). **Zu prüfen:** ob unser Export ebenfalls Positionen ausschließt und Beschädigung erkennt. |
| Slash | `/fc` bzw. `/fojjicore` (`Options.lua:3902`), Modulbefehle als Unterbefehle (`/fc bg …`, `FojjiCore_Battlegrounds/Run.lua:537-566`), außerdem `/pull` und `/break`. Diese verschwinden, sobald DBM/BigWigs da sind (`FojjiCore/Forever/Timers.lua:102-108`). | `/lt`, `/bt` (`BattleTime/Core/Commands.lua`), `/sg`, `/lte`. Gleichwertig. |
| Minimap/LDB | LibDataBroker + LibDBIcon. Links: Fenster, Rechts: Codex, Shift-Rechts: Schnellmenü, Mitte: Spiele (`Options.lua:1088-1140`). | Eigener `MinimapButton.lua` und `UI/Broker.lua`. Ein **Schnellmenü per Shift-Rechtsklick** fehlt bei uns. |
| Lokalisierung | `Addon.TR`: englischer Text ist der Schlüssel, `Addon.Tr(text)` fällt auf Englisch zurück. `Addon.Localize(fs)` umhüllt `SetText` und übersetzt automatisch (`FojjiCore/Locale.lua`). Es gibt 5 Sprachen (ko/fr/zh/ru/zhTW), aber **kein deDE/esES**. Die Battlegrounds-Texte sind fest englisch (`Page.lua:197ff`). | Schlüssel-basiert in 4 Sprachen, Werkzeug `make locale` prüft Platzhalter. **Unser System ist strenger und besser.** |
| Spieler-Kommunikation | `Messages.lua`: **ein** Präfix `FOJJICORE`, Themen `topic~serial~i~n~payload`, Stücke zu 230 Byte (höchstens 18), Sendeschlange alle 0,3 s mit Dedup nach Thema/Kanal/Ziel. Der Zusammenbau-Puffer ist auf 50 Einträge und 60 s begrenzt. GUILD und WHISPER nimmt das Addon nur an, wenn ein Hörer sich angemeldet hat. Geheime Werte werden abgelehnt, im Schlachtfeld wird nichts gesendet (`FojjiCore/Messages.lua:7-31, 91-219`). `VersionCheck.lua` macht Versionsrunden in der Gilde. | Jede Funktion hat ihr eigenes Protokoll (`Speedrun/FriendRace.lua`, `Assist/PartyQuestSync.lua`, `StreamGoal/PartySync.lua`, `LevelTimer_Core/Lib/GroupChat.lua`). **Es gibt keinen gemeinsamen Comm-Bus.** |
| Fehler/Perf | `Addon.Report` (Fehler dedupliziert an geterrorhandler), `Addon.Guard` (pcall). `Perf.lua`: Speicher/CPU je Addon, `Time` meldet ≥8 ms, `Dissect` zählt Frames/Texturen, SV-Größe, Kampf-Stichprobe (`FojjiCore/Perf.lua:34-262`). | `ns.SafeCall` plus Profiler im DataExtractor. Gleichwertig, bei uns sogar testbar. |
| Neuigkeiten | `WhatsNew.lua`: Tabelle je Version, wird einmal gezeigt (`newsSeen`, `:183-198`). | `UI/Changelog.lua` + `ChangelogData.lua`, 4 Sprachen. Gleichwertig. |

### 1.2 Muster, die besser sind als unsere (Kern)

1. **Gemeinsamer Comm-Bus** mit Stückelung, Drosselung, Dedup, begrenztem Puffer und Opt-in je Kanal (`FojjiCore/Messages.lua`). Bei uns bauen vier Module je eigene Präfix-Logik. Ein `LevelTimer_Core/Lib/Comm.lua` würde FriendRace, PartyQuestSync, StreamGoal-Sync und ein künftiges Gilden-Queue-Teilen vereinheitlichen.
2. **Mismatch-Warnung mit Handlungsanweisung** (`FojjiCore_Battlegrounds/Init.lua:9-20`): einmal, verzögert, mit klarer Anweisung.
3. **Selbstregistrierende Einstellungssuche**: Jedes Steuerelement meldet sich beim Erzeugen (`FojjiCore/UIKit.lua:58-62` → `Search.lua:23`). Die Suche ist unscharf (Levenshtein, `Search.lua:296`), merkt sich letzte Suchen, zeigt einen Brotkrumenpfad und **scrollt zum Treffer und lässt ihn aufblitzen** (`Search.lua:442-530`), dazu Tastaturnavigation. Wir haben eine Suche im OptionsBuilder (`LevelTimer_Core/Lib/OptionsBuilder.lua:84-90`) mit höchstens 10 Treffern. Was ihr gegenüber Fojji fehlt (Fuzzy-Treffer, Verlauf, Aufblitzen), ist zu prüfen.
4. **Theme-Repaint über schwache Registries**: `paint(fn)` registriert Malfunktionen, `repaint()` färbt alles live um (`UIKit.lua:52-89`).
5. **Abhängige Schalter ("Gates")** im deklarativen Grid: abhängige Zeilen werden ausgegraut (`UIKit.lua:2325-2668`).
6. **Einstellungen je Schlachtfeld** mit Erben von den globalen Werten: siehe 4.3.
7. **Vorschau-Modus mit Beispieldaten** für alle Schlachtfeld-Fenster (`FojjiCore_Battlegrounds/Run.lua:409-491`). Er läuft live, während man im Einstellungsfenster Werte ändert.

Schwächen bei Fojji, die wir **nicht** übernehmen sollten: die fest verdrahtete Seitenliste, der vollständige Aufbau aller Seiten schon beim Login, fehlendes deDE/esES und fest englische Texte in den Modulen. Tests gibt es dort keine.

---

## 2. Feature-Inventar je Modul

### FojjiCore (Kern)
- Einstellungsfenster mit Seitenleiste, Themes (u. a. ein "Native"-Theme, das eigene Widgets mit Blizzard-Vorlagen hinterlegt, `Skin.lua:8-40`; **kein** Umskinnen von Blizzard-Fenstern), globaler Schrift und LibSharedMedia.
- **QoL** (alles aus außer DEFAULT_ON, `QoL.lua:14`): Sound-Stummschaltung, Plündern, Auto-Annehmen von Beschwörung und Wiederbelebung, Gossip/Quests, Lehrer, Beutewert-Hinweis, nackt im Anprobefenster, Fehlermeldungsflut, Gegenstandsvergleich, Kamera, Wetter, Bildschirmeffekte, Haltbarkeit, Gegenstand zerstören, Chat und Chat kopieren, Gildenchat mit Levels, Alt-Klick zum Entzaubern (secure button, `:820`), Ein-Tasten-Angeln (`:895`), Soziales, Schlachtfeld-QoL (`:1595`), Questtext-Größe, Minimap, Chatverlauf über /reload (`:1875`), Wowhead-Link auf der Questkarte (`:1923`).
- **Movers**: Edit-Modus mit Geisterkästen, Bildschirmraster (jede 4. Linie heller) und Mittellinien. Pfeiltasten verschieben, Shift×10, "Alles zurücksetzen" (`Movers.lua:72-263`). **Ein Einrasten am Raster fehlt.**
- Gilde: Berufe der Mitglieder, "wer kann X herstellen", gebundene Materialien (`GuildUI.lua:4-9`), Versionsrunde.
- `/pull`, `/break`, `/range`, `/ab`, Grafik-CVar-Manager (`Graphics.lua:3-175`), Tooltip-IDs (`Tooltips.lua`).

### FojjiCore_Battlegrounds (nur Forever)
Siehe Abschnitt 4.

### FojjiCore_DungeonJournal (~31k Zeilen, größte Überschneidung mit Level Time)
- **Boss-Kills aus 5 Quellen**: `ENCOUNTER_END`, ersatzweise die NPC-ID von boss1-5/target/focus (`Runs.lua:102-152`), `BOSS_KILL` (`:170`), Speedrun-Splits (`:160-168`) und `LOOT_OPENED` mit `GetLootSourceInfo` (`:176-199`). Ein Lauf endet bei neuer Instanz, nach 3 h Leerlauf oder beim Reset-Text (über `INSTANCE_RESET_SUCCESS`, an die Gruppe weitergegeben, `:225-237`).
- **Flügel erkennen** (Düsterbruch, SM, LBRS/UBRS) über die NPC-IDs von Gegnern im Kampf (`Runs.lua:113-145`).
- **Beute-Wunschliste** je Charakter mit Alarm bei `LOOT_OPENED`/`START_LOOT_ROLL`. Erledigt sich selbst, sobald der Gegenstand besessen wird (`Runs.lua:239-400`).
- **Gold/h** (`GoldRate.lua`): Zeit zählt nur eingeloggt. Die Rate ist (Gold + Wert geplünderter Gegenstände)/Zeit, sichtbar ab 60 s. Es gibt Server-Tages-Töpfe für 30 Tage und eine accountweite Tagessumme (`:38-312`). Einnahmen und Ausgaben werden nach dem offenen Fenster und Hooks auf Repair/Taxi/Training zugeordnet (`:106-127`). Gegenstände zählen zum Händlerpreis oder zu einem gedeckelten AH-Preis, der höchstens 14 Tage alt sein darf (`:192-230`).
- **Instanz-Läufe** (bis 200, Gegenstandslisten nur für die letzten 20). Kills ohne Kampflog: `UNIT_DIED` zählt nur zuvor als angreifbar gesehene GUIDs (`:402-461`). **Zusammenführung** über die Kopie-ID in den Kreatur-GUIDs, wenn man binnen 30 min in dieselbe Kopie zurückkommt (`:514-554`).
- **Gruppen-XP-Fenster** (`Levelling.lua`): XP-Balken von Gruppe und Gilde über `FOJJI_GXP_V1`. Gedrosselt auf 0,5 s, im Kampf 2 s; der Gildenkanal 30-300 s, skaliert nach Anzahl Online (`:96-248`). Dazu XP/h der Sitzung mit "Zeit bis Level" ab 120 s (`:851-873`), Lagerfeuer-Panel (Forever) und ein GPH-Panel mit 7 Tagen und letzten Läufen.
- **Gilden-Bestenliste der Clear-Zeiten** (`Clears.lua`): Sie zählt nur, wenn die Uhr selbst startete und alle Bosse fielen. Abgleich per Prüfsummen (R/A/Q/N), **Erkennung angefangener Läufe** über Mitspieler derselben Kopie (`:557-680`).
- Quest-Ketten-Guides (`Guide.lua`), Quests je Dungeon mit Quest-Stand der Gruppe (`QuestList.lua`), Tier-0.5-Zeitleiste (`Tier05.lua`).
- **Karten**: gekachelte Dungeonkarten mit Boss-Pins, Zoom/Pan und **eigenen Routen zum Zeichnen** mit Undo (`Chart.lua`, `Routes.lua`, `RouteList.lua`), `/way` mit Pfeil, Pins mit Chat-Link, Weltmarker (`Beam.lua` über `C_Navigation`), Weltkarten-Overlay mit Gruppenpunkten (`WorldLayer.lua`), Kräuter und Erze (`Nodes.lua`), **Schiffs- und Zeppelin-Fahrplan** aus einem beobachteten Moment, in Gilde/Gruppe geteilt (`Ferry.lua`).
- Dock-Leiste unter dem Speedrun-Timer (Dungeon, Levelbereich, Quest-Bereitschaft der Gruppe).

### FojjiCore_Speedrun (alle Flavors)
- Dungeon-Speedrun-Timer im LiveSplit-Stil. Start bei Kampf, Pull, Instanz oder manuell; Ende beim Endboss, bei allen Bossen oder manuell (`SpeedrunSettings.lua:9-12`).
- Splits pro Boss mit Differenz zu Bestzeit, angeheftetem oder importiertem Lauf (`Speedrun.lua:203-241`); Pull- und Wipe-Zähler (`:647-717`); `Subscribe`-API für andere Module.
- **Neue Kopie erkennen**: Wird ein Boss mehr als 60 s nach seinem Kill erneut bekämpft, ist das eine neue Kopie; der neue Lauf zählt nicht für die Bestenliste (`:626-645`).
- Start und Reset durch den Gruppenleiter synchronisiert (`FojjiRun1`, `:323-365`), Export/Import (`FCSR1:`, deflate, `:817-880`), Demo-Lauf in den Optionen.

### Weitere (kurz)
- **BiS**: Ausrüstungsplan je Platz auf einem DressUpModel, Quellen und Kosten, Werte, Verzauberungen, Pre-Raid-Liste.
- **Codex**: Beutetabellen (Dungeons, Raids, Ruf, Ehre, Händler, Sets).
- **Games**: ~30 Minispiele mit Gilden-Bestenlisten.
- **Professions**: Guides, Lehrer, AH-Scan, Gegenstands-Ratgeber, Abklingzeiten über Charaktere, Gilden-Rezepte.
- **RaidTools**: Mechanik-Timeline-Alarme, Zuweisungen, CD-Pläne.
- **SpellRanks**: fehlende Zauberränge mit Kosten, Talentpläne.
- `_anniversary_` hat ältere v4.0.5-Kopien ohne Battlegrounds und Codex. Dort gibt es noch `DungeonJournal/Recap.lua`: eine Recap-Karte des Laufs mit Zeit, XP, Gold und Beute je Mitglied und einer Zeile "an Gruppe senden".

---

## 3. UI-Fähigkeiten

| Fähigkeit | Fojji | Wir | Bewertung |
|---|---|---|---|
| Deklaratives Einstellungsraster | `K.Grid` mit Section/Toggle/Slider/Color/Choice/Segment/Input/Button/Custom/Wide/Column, Gates, einklappbaren Abschnitten (`UIKit.lua:2246-2668`) | `OptionsBuilder.lua` mit Tooltips in 4 Sprachen | etwa gleich. **Gates und Ausgrauen** fehlen evtl. bei uns |
| Einstellungssuche | unscharf, Verlauf, Brotkrumen, Scrollen und Aufblitzen, Tastatur (`Search.lua`) | Suchfeld, 10 Treffer | Fojji besser |
| Tabellen | **keine** generische sortierbare Tabelle; Zeilen je Index wiederverwendet, Sortierköpfe je Modul | `TableView`, `TableOrder`, `TabStrip`, `Export` | **wir besser** |
| Diagramme | keine Bibliothek; BG-Karte als eigenes "Chart" | `UI/HistoryCharts.lua` | wir besser |
| Kartenoverlay | eigene, beschnittene BG-Karte mit getönter Karten-Art, Pins, **kollisionsfreien Beschriftungen** (`FojjiCore_Battlegrounds/Chart.lua:262-416`), Namen nur bei Mausover auf vollen Karten (`:115-128`), Mitspieler über die native `UnitPositionFrame` (`:434-472`). DJ: Routen zeichnen, Weltkarten-Layer | Eroberungsbalken auf Welt- und Schlachtfeldkarte (`BattleTime/UI/BattlegroundMapTimers.lua`) | Fojji deutlich weiter |
| Farbwähler | eigener HSV-Wähler (`UIKit.lua:1265-1636`) | Blizzard-ColorPicker? (nicht geprüft) | gering |
| Edit-Modus | Movers mit Raster, Mittellinien, Pfeiltasten | `LevelTimer_Core/Lib/EditMode.lua` | gleich; Fojji hat Raster und Pfeiltasten |
| Pixelgenauigkeit | `PixelLine`, `Crispen`, `RepixelAll`; Logo auf ganze Pixel gerundet (`FojjiCore_Battlegrounds/Init.lua:105-117`) | nicht systematisch | nett, niedrige Priorität |
| Text-Breiten | `TextWidth`/`PickFit`: misst Spalten und wählt die längste Variante, die passt (`UIKit.lua:2773-2808`). `BG.Fit` cacht gekürzte Namen 2 s (`Init.lua:297-334`) | Kürzen mit "...", Breite aus breitestem Text (InstanceRunTracker) | ähnlich; **PickFit (Kurz-/Langform je nach Platz)** lohnt sich |
| Stabile Breiten | Uhr-Labels werden mit der breitesten möglichen Zahl ("0:00"-Muster) bemessen, damit nichts springt (`Hud.lua:326-366`, `Queue.lua:446`) | teils (CARD_WIDTH fest) | übernehmen |
| Animierter Reiterstreifen | `SubTabs` mit animierter Markierung (`UIKit.lua:2019-2050`) | `TabStrip` statisch | kosmetisch |
| Schnellmenü (Zahnrad) | Zahnrad am Fensterkopf öffnet ein Menü direkt am Fenster (Schalter, Auswahl, Ausblenden, Hinweis wohin), `BG.Menu/Switch/Choice/HideItem` (`Init.lua:156-210`) | Einstellungen nur im Optionsfenster | **übernehmen**: Rechtsklick- bzw. Zahnradmenü an jedem Anzeige-Fenster |
| Einklappbare Fenster | Klick auf den Kopf klappt das HUD ein und zeigt den Spielstand neben der Uhr (`Hud.lua:338-366`) | nein | übernehmen für das BG-Fenster |
| Secure-Buttons | Klick zum Anvisieren über einen eigenen Secure-Layer, Änderungen im Kampf werden bis Kampfende zurückgestellt (`Enemies.lua:427-494`) | nur QuestItemButton | Muster vorhanden, auf BG übertragbar |
| Vorschau | jede BG-Ansicht mit Beispieldaten, live aus den Einstellungen (`Run.lua:409-491`, `Page.lua:148-163`) | nein (Edit-Modus zeigt Rahmen) | **übernehmen** |

**Was Fojjis UIs können und unsere nicht:**
- live gerenderte Schlachtfeld-Karte im eigenen Fenster
- Vorschau mit Beispieldaten
- Zahnradmenü direkt am Fenster
- einklappbares HUD
- Secure-Klick-Ziellisten
- unscharfe Einstellungssuche mit Sprung zum Treffer
- Routenzeichnen auf Dungeonkarten
- eigener HSV-Farbwähler
- Raster und Pfeiltasten im Edit-Modus

**Was unsere können und Fojjis nicht:**
- generische sortier- und filterbare Tabellen mit Export
- Historien-Diagramme
- 4 Sprachen inkl. deDE/esES
- automatisierte Tests

---

## 4. Deep Dive: FojjiCore_Battlegrounds vs. Battle Time

### 4.1 Aufbau im Vergleich

| | FojjiCore_Battlegrounds (~5000 Zeilen) | Battle Time (~2400 Zeilen ohne Locales) |
|---|---|---|
| Flavor | nur Forever (`.toc` 16001, `AllowLoadGameType: camelot`) | Retail, Era, TBC, Forever (`BattleTime/BattleTime.toc:1`) |
| Datenquelle | **Kartenpunkte** (`C_AreaPoiInfo` mit textureIndex und Beschreibungstext, `Match.lua:182-224`), **Score-Widgets** (`C_UIWidgetManager` TopCenter: DoubleStatusBar, IconAndText "x/y", StatusBar, `Match.lua:272-308`), **Rangliste**, **Schlachtfeld-Ansagen** (`CHAT_MSG_BG_SYSTEM_*`, `CHAT_MSG_MONSTER_YELL`, mehrsprachige Wortlisten, `Init.lua:450-467`, `Match.lua:431-512`) | Kartenpunkte (umkämpftes Symbol plus Zeit seit dem ersten Sehen, `BattleTime/Assist/BattlegroundStatus.lua:181-222`), Rangliste, Match-State. **Keine Chatzeilen** (`BattlegroundStatus.lua:7-8`) |
| Schlachtfeld-Definitionen | `BG.Defs` für AB, **Darkspear Islands (DS, Forever-eigen)**, WSG, AV mit Knoten (Position, Art, Besitzer, POI-Basis), Ziel-Punktzahl, Teamgröße, Punktrate je gehaltener Basis, Flaggen-Reset, AV-Generäle (`Init.lua:496-560`). Für unbekannte BGs gibt es eine Rückfall-Definition (`BG.OtherDef`, `:562-565`) | Eroberungszeiten nur für AV (300 s) und AB (60 s) nach Instanz-ID (`BattlegroundStatus.lua:201-205`); **DS und WSG fehlen** |
| Takt | ein Treiber-Frame, nur sichtbar, solange etwas läuft (`Run.lua:7-16`), Neuzeichnen mehrmals pro Sekunde, Dirty-Flags (`M.dirty`, `M.rosterDirty`) | `ns.Every` 1 s / 3 s, Texte nur bei Änderung |
| Geheime Werte | `BG.Plain` vor jedem Lesen (`Init.lua:356-361`). Gesundheit wird **ungelesen** an StatusBar und Text gereicht (`Enemies.lua:18-56`) | `ns.IsSecret`. Ranglisten-Zahlen nur über `SetText(AbbreviateNumbers(x))`, Sortierung nativ über `SortBattlefieldScoreData` (`BattleTime/UI/BattlegroundOverview.lua:4-8`). **Bei uns sauberer dokumentiert** |
| Selbstkalibrierung | **lernt** aus Beobachtung und speichert in `db.learned` (`Init.lua:258-262`): Eroberungszeit (gleitender Mittelwert nur bei exakt beobachteten Angriffen, 0,7-1,4×, `Match.lua:65-77`), Punktrate je Anzahl Basen (Median der letzten 7 Proben, `Match.lua:242-270`), Flaggen-Reset-Zeit (`:436-441`), Karten-ID | feste Konstanten |

### 4.2 Funktion für Funktion

| Funktion | Fojji | Battle Time | Qualitätsunterschied |
|---|---|---|---|
| **Eroberungs-Timer** | ja. Er nutzt `GetAreaPOISecondsLeft`, wenn vorhanden, sonst die eigene Uhr. Beginn exakt aus der Chat-Ansage, sonst "ungefähr" markiert (`nd.loose`), wenn der Angriff erst beim Betreten oder nach /reload gesehen wurde (`Match.lua:46-63`). Abgelaufene Uhr ohne Rückmeldung: Angreifer bekommt den Punkt (`M.Expire`, `:107-116`) | ja, über das erste Sehen des umkämpften Symbols; nach /reload ohne Zeit (`BattlegroundStatus.lua:207-217`). Balken mit Wappen und Klick zum Teilen (`BattleTime/UI/CaptureBar.lua`) | Fojji genauer (Chat-Ansage = exakter Start, lernt die echte Dauer, deckt DS ab). Unser Balken-UI und das Teilen sind besser |
| Timer auf der Karte | im eigenen HUD (Zeit neben dem Knoten) | auf **Blizzards** Welt- und Schlachtfeldkarte (`BattlegroundMapTimers.lua`) | verschiedene Ansätze; unserer stört nicht und braucht kein Extrafenster |
| **Eigene BG-Karte (HUD)** | ja: beschnittene, getönte Karten-Art, Pins mit Zustand, kollisionsfreie Beschriftungen, Mitspieler-Punkte nativ (`UnitPositionFrame`) mit eigenem Ersatz, Flaggen auf der Karte, Hover-Tooltip mit Mitspielern (`Chart.lua`) | nein | großer Abstand |
| Spielstand-Leiste | Punkte mit Balken zum Ziel, Flaggen-Einnahmen als Punkte, AV-Türme und -Friedhöfe als Zähler (`Hud.lua:202-303`) | Spielstand bzw. Countdown im Kopf, AV-Stände je Fraktion (`BattleTime/UI/BattlegroundDisplay.lua:1-6`) | Fojji liest die Widgets (Punkte) aus, wir nicht |
| **Sieg-Prognose** | AB/DS: wer gewinnt, wann, mit welchem Endstand, inkl. laufender Eroberungen (simuliert Ereignis für Ereignis), und **"braucht N Basen zum Drehen"** (`Match.lua:314-361`, Anzeige `Hud.lua:305-318`) | nein | großer Abstand, hoher Spielerwert |
| **Flaggenträger** | aus den Ansagen (aufgenommen, fallen gelassen, zurück, erobert, Reset; Name über Ranglisten-Abgleich), dazu Arena-Units als "gesehene Träger" (`Match.lua:406-474, 528-535`). Zellen mit Klassenfarbe und Gesundheit (`Hud.lua:368-430`) | nein | fehlt komplett (WSG, DS) |
| Flaggen-Rückkehr-Timer | Balken "Flagge kehrt zurück" mit gelernter Zeit (`Bars.lua:127-133`) | nein | fehlt |
| **AV-Generäle** | Gesundheit von Vanndar, Balinda, Drek'Thar und Galvangar, sobald man oder ein Mitspieler sie sieht (`Init.lua:549-554`, `Enemies.lua:116-134`, `Hud.lua:432-489`) | nein | fehlt |
| **Gegnerteam-Liste** | Liste aus der Rangliste mit Klassenfarbe. Gesundheit aus eigenen Units (target, focus, Nameplates, mouseover, Arena) mit Rang (`Enemies.lua:65-187`). Letzte Gesundheit bleibt einige Sekunden gedimmt stehen (`keepSeen`). **Klick zum Anvisieren** über Secure-Buttons; die Reihenfolge ändert sich nur außerhalb des Kampfs (`:316-340, 427-494`) | nein. Die Shift+Tab-Übersicht zeigt alle Spieler, aber keine Gesundheit und kein Anvisieren | fehlt |
| **Rangliste / Shift+Tab** | nein (nutzt die Rangliste nur intern) | ja: mittige Übersicht beim Halten von Shift+Tab, Fraktionsfilter, native Sortierung, eigene Zeile oben, Klassenverteilung je Team, Spalte mit laufenden Eroberungen (`BattlegroundOverview.lua`, `BattlegroundKey.lua`) | **wir voraus** |
| **Match-Historie** | bis 300 Partien (Standard 100): Zeit, BG, Seite, Ergebnis, Dauer, Endstand A/H, Ehre, KB, HK, Tode (`Log.lua:11-31`). Fenster mit 6 Spalten und Siegquote je BG (`:33-60`); **nicht sortierbar, kein Filter** | je Charakter in `ns.character.battlegrounds`, **ohne Limit**: Ergebnis, Dauer, KB, Tode, HK, Ehre, **Schaden, Heilung, Marken, Ruf** (`BattleTime/Tracking/BattlegroundHistory.lua:1-11`). Tabellen über TableView (sortierbar), Detailansicht je Partie, Bilanz je BG, Charakterwahl, Level-Time-Integration (`BattlegroundHistoryWindow.lua`, `BattlegroundTables.lua`) | **wir voraus**. Fojji speichert dafür den **Endstand (Punkte A/H)**, wir nicht |
| Doppelte Buchung | Dedup: gleiches BG, gleiches Ergebnis, < 300 s (`Log.lua:24-26`) | matchId je `PLAYER_ENTERING_WORLD` (`BattlegroundHistory.lua:11`) | unseres robuster |
| Ehre | aus der Rangliste (Ehre gewonnen) in der Historie | in der Historie plus `Tracking/HonorCounter.lua` (Level Time) | wir voraus |
| **Marken** | nur das Symbol (`Init.lua:156-185`) | Anzahl je BG, Zuwachs der Sitzung, Rate pro Stunde (`BattleTime/Assist/BattlegroundMarks.lua`), in der Historie | **wir voraus** |
| Ruf | nein | Ruf-Zuwachs der BG-Fraktionen je Partie | **wir voraus** |
| **Warteschlangen-Timer** | Balken: Wartezeit gegen die Schätzung (`Bars.lua:73-80`) | Text in der Anzeige (`BattlegroundStatus.lua:44-63`) | gleichwertig, Fojji hübscher (Balken) |
| **Restzeit zum Betreten** | Balken plus **Ton bei 10 s** (`Bars.lua:55-71`) | `Assist/ReadyTimer.lua` (Level Time, Textzeile), **nicht in Battle Time allein** | Fojji: Ton und Balken. Bei uns fehlt es in Battle Time allein |
| **Geistheiler-Welle** | Balken über `GetAreaSpiritHealerTime` (`Bars.lua:120-125`) | nein | fehlt, billig |
| **Start-Countdown** | Balken. Blizzards TimerTracker wird nur ausgeblendet (Alpha 0, kein Eingriff, `Bars.lua:86-106`). Start zusätzlich aus Ansagen ("1 minute", "30 seconds") (`Match.lua:500-512`) | START_TIMER mit Restzeit im Kopf (`BattlegroundStatus.lua:150-160`) | ähnlich; Fojji hat den Chat als Ersatz |
| **Gilden-Warteschlange** | kleines Fenster: eigene Schlange und darunter Gildenmitglieder in Schlangen. Nachricht `BGQ` "1;KLASSE;KEY:sek,…", ohne Antworten, gebündelt, nicht im Kampf oder in Instanzen gesendet. Erkennt Offline-Gehen am Systemtext, Ton beim Beitritt, Filter "nur meine BGs" (`Queue.lua:1-25, 107-125, 143-215`) | nein | fehlt; mittlerer Aufwand, braucht einen Comm-Bus |
| **Teilen im Chat** | nein ("nothing sent", `Match.lua:5-6`) | Klick auf einen Eroberungsbalken sendet die Zeit an die Gruppe, Shift+Klick alle; Abklingzeit 10 s; Rückfall in den eigenen Chat (`BattleTime/Assist/BattlegroundShare.lua`) | **wir voraus** |
| Einstellungen je BG | ja: `db.per[KEY]` überschreibt bis zu 27 Schlüssel, Rest geerbt; Rechtsklick übernimmt den globalen Wert (`Init.lua:286-353`, `Page.lua:54-147`) | nein | sinnvoll (AV vs. WSG brauchen andere Layouts) |
| Vorschau | `/fc bg preview ab|ds|wsg|av` und ein Button in den Einstellungen; Beispielgegner mit Gesundheit (`Run.lua:409-491`) | nein | übernehmen |
| Debug | `/fc bg health` (Gesundheits-Quellen), `/fc bg debug` (Unit-Abgleich live, `Run.lua:493-535`) | DebugLog-Checks im Extractor (`LT592.bg.status`, `LT600.bg.marks`) | gleichwertig |
| Unbekannte BGs | Rückfall: Knoten werden aus den gemeldeten POIs erzeugt (`Match.lua:166-171`) | Kartenpunkte generisch, aber ohne Eroberungszeit (nur AV/AB) | Fojji robuster |
| Namen in Forever | Forever-Namen sind Vorname plus Nachname. `BG.NameKey`/`UnitKeys`/`UnitIs` behandeln gleiche Vornamen (`Init.lua:375-405`) | eigene Zeile per GUID (`GetScoreInfoByPlayerGuid`), sonst Vorname + Klasse + Fraktion (`BattlegroundStatus.lua:96-125`) | beide gut; unsere GUID-Variante ist sicherer |

### 4.3 Bemerkenswerte Implementierungstechniken bei Fojji (BG)

1. **Mehrere Quellen pro Zustand**: Kartenpunkt (Zustand), Chat-Ansage (exakter Zeitpunkt), Widget (Punkte) und Arena-Units (Flaggenträger). Jede Quelle füllt Lücken der anderen. Bei uns hängt alles an den Kartenpunkten, und unser Kommentar verneint eine Chat-Ersatzquelle ausdrücklich.
2. **Ansagen ohne Muster mit Namens-Capture**: Wortlisten in 8 Sprachen pro Ereignis, der Spieler wird gefunden, indem man den **längsten Ranglistennamen** als ganzes Wort in der Zeile sucht (`Init.lua:446-449`, `Match.lua:397-404`). Das ist robust gegen Satzstellung. Bei uns ginge das über `ChatPatterns.lua` mit unseren 4 Sprachen.
3. **Lernen statt Raten**: Eroberungszeit, Punkte-Rate und Flaggen-Reset werden gemessen und mit Plausibilitätsfenster gespeichert. Das passt zu unserer Regel "Forever-Daten, Unbekanntes mit Hinweis": gemessene Werte schlagen Konstanten.
4. **"Ungefähr"-Kennzeichnung** (`nd.loose`, `rough` beim Flaggenbalken): Unsichere Zeiten werden markiert statt versteckt.
5. **Prognose als Ereignis-Simulation** über geplante Eroberungsenden (`Match.lua:314-361`).
6. **Secure-Layer** getrennt von der sichtbaren Liste; im Kampf werden Änderungen zurückgestellt (`E.pending`).
7. **Blizzard-Elemente nur ausblenden**, nie verändern (TimerTracker-Alpha).
8. **Einheitliche Fensterkopf-Komponente** `BG.Header` (Ziehen, Einklappen, Zahnrad, Schließen, `Init.lua:42-155`).

### 4.4 Wo Battle Time klar besser ist
- Mehr Flavors (Era/Retail/TBC), lokalisiert in 4 Sprachen.
- Shift+Tab-Rangliste mit nativer Sortierung, Fraktionsfilter und Klassenverteilung.
- Historie: unbegrenzt, je Charakter, sortierbar, Detailansicht, Schaden/Heilung/Marken/Ruf, Bilanz, Level-Time-Integration, robuste Einmal-Buchung.
- Marken-Zähler mit Rate, Ruf je Partie.
- Teilen von Eroberungszeiten in den Chat.
- Timer auf Blizzards Karten.
- Tests und strikte Behandlung geheimer Werte.

---

## 5. Lehren und Empfehlungen (priorisiert)

### P1: hoher Spielerwert, Forever-Fokus
1. **Darkspear Islands (DS) und WSG unterstützen.** Eroberungszeit für DS eintragen (Fojji-Annahme 60 s, `Init.lua:513`; **im Spiel messen**, DebugLog-Check), Knotennamen und Flaggen-Modus "eine Flagge". Ohne das ist Battle Time auf einem der Forever-BGs blind.
2. **Schlachtfeld-Ansagen als zweite Quelle** (`CHAT_MSG_BG_SYSTEM_ALLIANCE/HORDE/NEUTRAL`, Yells). Daraus kommen der exakte Angriffsbeginn (dann ist der Timer nach /reload kein Ratespiel mehr), Flaggenereignisse und der Startzeitpunkt. Umsetzung über `ChatPatterns` bzw. Wortlisten je Sprache, Spieler per Ranglisten-Abgleich. Vorher klären, ob Forever diese Chatzeilen als SecretValue liefert (API-Docs, sonst DebugLog-Check).
3. **Flaggenträger und Flaggen-Rückkehr-Timer** (WSG/DS) in der BG-Anzeige, mit Klassenfarbe.
4. **Spielstand aus den Widgets und Sieg-Prognose** (AB/DS): Punkte lesen (`C_UIWidgetManager`), Rate je gehaltener Basis, Endzeit und Endstand, "braucht N Basen". Endstand A/H zusätzlich in der Historie speichern.
5. **Gelernte Zeiten** (Eroberung, Punkt-Rate, Flaggen-Reset) als Datenschicht mit Plausibilitätsfenster, Rückfall auf Konstanten. Unsichere Zeiten "≈" markieren.

### P2: mittlerer Wert
6. **Timer-Balken-Stapel** in Battle Time: Warteschlange mit Schätzung, Restzeit zum Betreten **mit Ton bei 10 s** (auch ohne Level Time), Geistheiler-Welle (`GetAreaSpiritHealerTime`), Start, optional Blizzards Countdown ausblenden (nur Alpha).
7. **Vorschau mit Beispieldaten** für alle BG-Fenster (`/bt preview av`), live gekoppelt an die Optionen. Hilft auch beim Klick-Dummy-Abgleich.
8. **AV-Generäle mit Gesundheit** (Units nach NPC-ID, Gesundheit ungelesen an StatusBar, da geheim).
9. **Zahnrad- bzw. Rechtsklickmenü an Anzeige-Fenstern** als Core-Baustein (Schalter, Auswahl, "ausblenden, zurückholen unter …"); dazu das **einklappbare Fenster** mit Kurzinfo im Kopf.
10. **Gemeinsamer Comm-Bus im Core** (Präfix, Stückelung, Dedup, Drossel, Opt-in, nicht im BG senden), danach FriendRace, PartyQuestSync und StreamGoal-Sync darauf umziehen.

### P3: größer oder Nische
11. **Eigene BG-Karte im HUD** (beschnittene Karten-Art, Pins, Mitspieler über `UnitPositionFrame`, Flaggen, kollisionsfreie Beschriftungen). Großer Aufwand; unsere Karten-Overlays auf Blizzards Karte decken den Kern ab.
12. **Gegnerteam-Liste mit Gesundheit und Klick zum Anvisieren** (Secure-Buttons, Kampfsperre). Aufwendig und taint-sensibel.
13. **Gilden-Warteschlange** (braucht Punkt 10).
14. **Einstellungen je Schlachtfeld** mit Erben.
15. Einstellungssuche verbessern (Fuzzy, zum Treffer springen und aufblitzen, Verlauf). Profile-Export: Positionen ausschließen, Beschädigung prüfen. Mismatch-Warnung mit Handlungsanweisung. Edit-Modus mit Raster und Pfeiltasten.
16. Level Time (aus DungeonJournal und Speedrun): Flügel-Erkennung über NPC-IDs, Kill-Erkennung über `LOOT_OPENED`/`GetLootSourceInfo` als weitere Quelle, "Boss erneut bekämpft > 60 s = neue Kopie", Beute-Wunschliste, Gruppen-XP-Balken, Schiffsfahrplan. Vieles davon haben wir schon in anderer Form (InstanceCopy über die zoneUID, `Tracking/InstanceCopy.lua`; Boss-Splits mit Bestzeit, `UI/InstanceRunTracker.lua`; Geld nach Art, `Tracking/MoneyCounter.lua`; Speedrun mit LiveSplit-Export, FriendRace und RunCheck). Nur gezielt ergänzen.

---

## 6. Paritäts-Lückenliste

| Feature | Fojji | Battle Time / Level Time | Aufwand | Priorität |
|---|---|---|---|---|
| Darkspear Islands (Eroberungszeit, Knoten, Flagge) | ja | nein | S-M | P1 |
| WSG-Unterstützung (Flaggen) | ja | nein | M | P1 |
| BG-Ansagen als Quelle (exakter Angriffsbeginn, Flaggen, Start) | ja | nein | M | P1 |
| Flaggenträger mit Klasse/Gesundheit | ja | nein | M | P1 |
| Flaggen-Rückkehr-Timer | ja | nein | S | P1 |
| Spielstand aus Widgets (Punkte A/H) | ja | nein | S | P1 |
| Sieg-Prognose inkl. "braucht N Basen" | ja | nein | M | P1 |
| Endstand A/H in der Historie | ja | nein | S | P1 |
| Gelernte Eroberungs- und Rate-Zeiten, "≈"-Kennzeichnung | ja | nein (Konstanten) | M | P1 |
| Restzeit zum Betreten mit Ton bei 10 s (Battle Time allein) | ja | **erledigt** (v4.1: Balken, Ton bgReadySound); Feinschliff LT-647 | - | - |
| Geistheiler-Wellen-Timer | ja | **erledigt** (v4.1, LT-623) | - | - |
| Warteschlangen-Balken mit Schätzung | Balken | **erledigt** (`BattleTime/UI/QueueBar.lua`) | - | - |
| Start-Countdown als Balken, Blizzard-Countdown ausblenden | ja | Text im Kopf, Blizzards Countdown bleibt (LT-624 offen) | S | P3 |
| Vorschau-Modus mit Beispieldaten | ja | **vorhanden** (`BT_PREVIEW`, `BattlegroundStatus.CyclePreview`); als Umschalter: LT-655 | - | - |
| AV-Generäle mit Gesundheit | ja | nein | M | P2 |
| Zahnrad/Rechtsklick-Menü am Fenster | ja | **vorhanden** (v4.2, `LevelTimer_Core/Lib/QuickMenu.lua`) | - | - |
| Einklappbares BG-Fenster | ja | **vorhanden** (v4.1, LT-628; Rest LT-642) | - | - |
| Gemeinsamer Comm-Bus im Core | ja | **vorhanden** (v4.2, `LevelTimer_Core/Lib/Comm.lua`, `CommFojji.lua`); Umzug der Alt-Protokolle offen | - | - |
| Eigene BG-Karte (HUD) mit Pins und Mitspielern | ja | nein (Overlay auf Blizzard-Karte) | L | P3 |
| Gegnerteam-Liste mit Gesundheit und Klick-Anvisieren | ja | nein | L | P3 |
| Gilden-Warteschlange | ja | **vorhanden** (v4.2, LT-631, auch Freunde); Extras LT-644, LT-646 | - | - |
| Einstellungen je Schlachtfeld | ja | nein | M | P3 |
| Fallback-Definition für unbekannte BGs (Eroberungszeit) | ja | teilweise (LT-633) | S | P3 |
| Shift+Tab-Rangliste | nein | **ja** | - | (wir voraus) |
| Historie sortierbar, Detail, Schaden/Heilung/Marken/Ruf | einfach | **ja** | - | (wir voraus) |
| Marken-Zähler mit Rate | nein | **ja** | - | (wir voraus) |
| Eroberungszeiten im Chat teilen | nein | **ja** | - | (wir voraus) |
| Timer auf Blizzards Welt- und BG-Karte | nein | **ja** | - | (wir voraus) |
| Einstellungssuche: Fuzzy, Sprung, Aufblitzen, Verlauf | ja | Sprung und Hervorhebung vorhanden; Fuzzy, Verlauf, Tastatur fehlen (LT-634, Abschnitt 8) | M | P2 |
| Mismatch-Warnung mit Handlungsanweisung | ja | **vorhanden** (einmalige Chatzeile nach dem Login, `BattleTime/Core/Bootstrap.lua`) | - | - |
| Profil-Export ohne Positionen, Beschädigung prüfen | ja | prüfen (LT-547); Kopierfeld/Import-UX LT-657 | S | P3 |
| Edit-Modus: Raster, Pfeiltasten | ja | **vorhanden** (Raster mit Einrasten, Pfeiltasten 1/10 px; LT-636 nur noch Spielprüfung) | - | - |
| Dungeon: Flügel-Erkennung über NPC-IDs | ja, ab dem ersten Pull | erst nach dem ersten Bosskill (LT-318); LT-650 | M | P2 |
| Dungeon: Kill-Quelle LOOT_OPENED/GetLootSourceInfo | ja | prüfen | S | P3 |
| Dungeon: Boss erneut > 60 s = neue Kopie | ja | InstanceCopy (zoneUID) | S | P3 |
| Beute-Wunschliste mit Alarm | ja | nein | M | P3 |
| Gruppen-/Gilden-XP-Balken | ja | nein (FriendRace nur Level-Zeiten) | M | P3 |
| Clear-Zeiten-Bestenliste in der Gilde | ja | nein | L | P3 |
| Schiffs/Zeppelin-Fahrplan | ja (feste Umläufe, Minimap, Karte, Liste) | lernt aus Fahrten, Anzeige nur am Anleger (`Assist/TransportTimes.lua`); LT-649 | L | P2 |
| Routen auf Dungeonkarten zeichnen | ja | nein | L | P3 |
| Gilden-Warteschlange: Gruppen je BG, längste Wartezeit zuerst, Statusfarben, eigener Pop (7.1) | ja | flache Zeilen, nach Name | S | P2 (LT-646) |
| BG-Balken: Zeit ≤ 10 s rot, Marken-Symbol, Kurztext, Schalter je Balkenart (7.2) | ja | teilweise | S | P3 (LT-647) |
| BG-Verlauf: Unentschieden, Ergebnis farbig, Siegquote-Kacheln, Verlauf leeren (7.3) | ja | "unbekannt", ohne Kacheln | S | P2 (LT-648) |
| Eroberung nach Betreten oder /reload als Obergrenze "< m:ss" (7.4) | ja | ausgeblendet | S | P1 (Kommentar an LT-621) |
| Instanzläufe: Reset an Gruppe, Kills aus XP-Zeilen, Spalten Gold/Gegenstände (7.6) | ja | lokal, ohne Spalten | M | P2 (LT-651) |
| Edit-Modus: Koordinaten der Auswahl, Ende beim Ladebildschirm (7.7) | ja | nein | S | P3 (kein Ticket) |
| Einstellungen: Zurücksetzen je Einstellung mit "geändert"-Markierung (8.3) | ja | nur je Unterseite | M | P1 (LT-653) |
| Einstellungen: Größe ziehbar, Größe/Position/letzte Seite gemerkt (8.3) | ja (Größe) | nein | S | P2 (LT-654) |
| Einstellungen: Begründung an ausgegrauten Optionen, "n an" je Abschnitt, Vorschau-Umschalter (8.3) | ja | ausgegraut ohne Tooltip | S | P2 (LT-655) |
| Einstellungen: Seite "Addons" für Schwester-Addons (8.3) | ja (Module-Seite) | nein | M | P2 (LT-656) |
| Profile/Kopierfeld: "Kopiert!", Name beim Import (8.3) | ja | einfach | S | P3 (LT-657) |
| Einstellungsfenster-Paket (Elternticket) | - | - | L | LT-652 |

Offene Prüfpunkte, bevor Tickets entstehen: Liefert Forever `GetAreaPOISecondsLeft` in DS/AB? (Unser Log sagt für AV nein, Fojji fragt es trotzdem ab.) Sind die `CHAT_MSG_BG_SYSTEM_*`-Texte in Forever lesbar (nicht secret)? Wie lauten die Widget-IDs bzw. -Typen der DS-Punktanzeige? Wie lange dauert die DS-Eroberung wirklich? Diese Fragen gehören als DebugLog-Checks in `LevelTimer_DataExtractor/Debug/DebugChecks.lua`.

---

## 7. Detailvergleich: Funktionen, die wir schon haben (Stand v4.3)

Diese Funktionen nennt LT-616 als "bewusst ausgelassen" oder als schon vorhanden. Hier steht, welche Einzelheiten Fojji trotzdem besser macht. Pfade: Fojji relativ zu `AddOns/`, unsere relativ zum Repo. Spielerunwichtige Details sind weggelassen.

### 7.1 Gilden- und Freundes-Warteschlange
Unsere Seite: `BattleTime/Assist/BattlegroundGroupQueue.lua` und `BattleTime/UI/BattlegroundGroupQueueLines.lua`. Fojji: `FojjiCore_Battlegrounds/Queue.lua`.

Fojji hat zusätzlich:
- **Gruppen je Schlachtfeld.** Jede Gruppe hat eine Kopfzeile mit Marken-Symbol, Anzahl und eigener Wartezeit (`Queue.lua:547-586`). Die Gruppe mit der eigenen Schlange steht oben, danach die vollste, dann nach Name. Innerhalb einer Gruppe kommt der Pop zuerst, dann die **längste Wartezeit**, dann der Name (`:493-504`). Wir zeigen flache Zeilen und sortieren nur Pop vor Name.
- **Zustand farbig.**
  - Beigetreten: Akzentfarbe.
  - Verlassen: rot.
  - Pop: grün.

  Der Name steht in Klassenfarbe (`:600-617`). Für uns gilt: Farbe nie allein, also immer mit Text.
- **Eigener Pop bleibt sichtbar** als "Schlange offen m:ss", bis er abläuft (`:469-475`).
- **Leer- und Überlauftext** ("Niemand aus der Gilde in einer Schlange", "und n weitere", `:533, 624-630`).
- **Filter und Bedienung:**
  - nur Schlachtfelder, für die ich selbst warte
  - einzelne Schlachtfelder ausblenden
  - Kopf klickbar zum Einklappen, der Zustand wird gespeichert
  - Fenster minimieren
  - "auch zeigen, wenn sonst niemand wartet"
  - Schätzung ein oder aus
  - Zeilenzahl 3-40 (Standard 20; wir zeigen fest 10)
- **Ton**, wenn ein Gildenmitglied neu in meine Schlange kommt (Standard aus, `:181-192`). Er steht schon in LT-644.
- **Senderegel.** Fojji sendet auch im Kampf und hält nur in Dungeons und Raids zurück; die Nachricht geht nach dem Verlassen raus (`:46-49, 304`). Wir senden im Kampf nicht. Beide erkennen Offline-Gehen am Systemtext und vergessen Einträge nach 180 s.
- **Teilen ist bei Fojji standardmäßig an.** Bei uns ist es für Gilde und Freunde aus (Opt-in, bewusst so).

Wir sind voraus: Wir teilen auch mit Freunden per Flüstern und unterdrücken dabei den Fehler "Spieler nicht gefunden", und wir lesen Fojjis Format mit.

Tickets: LT-644 (Ton, Filter, Zeilen, eigenes Fenster) und LT-646 (Gruppen, Sortierung, Status, Pop).

### 7.2 Balken: Warteschlange, Betreten, Geistheiler, Start
Unsere Seite: `BattleTime/UI/QueueBar.lua` und `BattleTime/UI/BattlegroundDisplay.lua`. Fojji: `FojjiCore_Battlegrounds/Bars.lua`.

Fojji hat zusätzlich:
- **Eigener, verschiebbarer Balkenstapel.**
  - Rechtsklick auf einen Balken öffnet sein Menü.
  - Die Breite ist wählbar: 150-340, voreingestellt 180/210/260 (`Bars.lua:178-213`).
  - Bei uns sitzen die Balken im Schlachtfeld-Fenster. Das reicht, ein eigener Stapel lohnt nicht.
- **Eigenes Symbol und eigene Farbe je Balkenart.**
  - Warteschlange: Akzent.
  - Betreten: gold.
  - Geistheiler: blau.
  - Flagge: grün.

  Warteschlangen- und Betreten-Balken tragen das Marken-Symbol des Schlachtfelds (`:14-19, 331`).
- **Restzeit zum Betreten:** Unter 10 s wird die **Zeit rot** (`:340`). Bei uns wird die Füllung orange und der Text bleibt weiß. Der Ton bei 10 s ist bei beiden gleich, nur der Klang unterscheidet sich.
- **Kurzform des Texts bei wenig Platz:** "Betreten: Arathibecken" wird zu "Arathibecken" (`:321`).
- **Abgelaufene Balken bleiben kurz stehen:** 0,6 s, Flaggenbalken 8 s (`:277`).
- **Füllung jedes Frame** statt einmal pro Sekunde (`:156-175`). Das wirkt flüssiger, ist aber bei uns bewusst gedrosselt (Performance-Regel).
- **Schalter je Balkenart** (`:197-204`).
- **Blizzards Start-Countdown ausblenden** (nur Alpha, Standard an, `:86-106`). Das steht in LT-624.

Wir sind voraus: Überfällige Warteschlangen werden mit "+" markiert, und alles steht in einem Fenster statt in zwei.

Ticket: LT-647.

### 7.3 Schlachtfeld-Verlauf
Unsere Seite: `BattleTime/Tracking/BattlegroundHistory.lua` und `BattleTime/UI/BattlegroundTables.lua`. Fojji: `FojjiCore_Battlegrounds/Log.lua`.

Fojji hat zusätzlich:
- **Endstand "A : H"** als Spalte (`Log.lua:131`). Das steht in LT-620.
- **Unentschieden** als eigenes Ergebnis (`:20`). Bei uns wird daraus "unknown" (`resultOf`).
- **Ergebnis farbig:** Sieg grün, Niederlage rot, Unentschieden gedimmt (`:187-189`).
- **Siegquote-Kacheln** der 4 häufigsten Schlachtfelder oben ("x von y gewonnen, z %", `:143-157`).
- **Verlauf abschaltbar, Größe einstellbar** (20-300, Standard 100), dazu "Verlauf leeren" (`:28, 214`). Wir speichern unbegrenzt je Charakter. Das ist gewollt, ein Löschen mit Rückfrage fehlt aber.

Wir sind deutlich voraus:
- Schaden, Heilung, Marken, Ruf, KB, Tode und HK
- sortierbare Tabellen mit Vorlagen
- Serie und Ehre pro Stunde
- Charakterwahl
- Detailansicht
- robustere Einmal-Buchung

Ticket: LT-648.

### 7.4 Eroberungs-Timer, Karten-Timer, Teilen, Shift+Tab, Marken
- **Eroberungs-Timer.** Wenn man einen laufenden Angriff erst beim Betreten oder nach /reload sieht, zeigt Fojji eine **Obergrenze "< m:ss"**. Der Tooltip sagt "höchstens m:ss übrig". Beim nächsten exakten Signal wird die Zeit genau (`Match.lua:54-60`, `Chart.lua:189, 276-277`). Wir blenden solche Angriffe aus (`BattlegroundStatus.lua`, Zeit nil).
- **Gelernte Eroberungszeit.** Fojji übernimmt Messungen nur im Fenster 0,7- bis 1,4-fach (`Match.lua:41-43, 68-73`). Beides steht als Kommentar an LT-621.
- **Tooltip am Kartenpunkt.** Fojji zeigt "X greift an", "gehalten von …", "zerstört von …" und bei Flaggen "getragen von", "liegt am Boden" oder "zurück in etwa". Die Uhr ist in der Farbe des Angreifers unterstrichen, mit einem pulsierenden Ring (`Chart.lua:177-246`). Der Text ist für unsere Kartenbalken übertragbar, sobald WSG und DS kommen (LT-617). Kein eigenes Ticket.
- **Kein Ton und kein Aufblitzen kurz vor Ende**, bei keinem von beiden. Unsere Zeit wird bei 10 s gold.
- **Shift+Tab-Rangliste, Marken-Zähler, Teilen im Chat und Timer auf Blizzards Karten:** Fojji hat davon nichts. Wir sind voraus mit:
  - Wappen und Fraktionsfüllung
  - kürzester Zeit zuerst
  - Klick zum Teilen
  - Overlay auf Welt- und Schlachtfeldkarte
- **Slash-Befehle.** Fojji kennt `/fc bg preview ab|ds|wsg|av` (derselbe Befehl schaltet wieder aus), `off/hide`, `enable/disable` und `move` (`Run.lua:537-566`). Ein Ein/Aus-Schalter per Befehl fehlt uns, hat aber geringen Wert.

### 7.5 Schiffs- und Zeppelin-Fahrplan
Unsere Seite: `Assist/TransportTimes.lua`, `UI/TransportDisplay.lua` und `UI/TransportWorldMap.lua`. Fojji: `FojjiCore_DungeonJournal/Ferry.lua`, Daten in `Data/Ferries.lua`.

Fojji hat zusätzlich:
- **Feste Umlaufzeiten.** Für 12 Schiffe sind der Umlauf und die Ankunft und Abfahrt je Anleger hinterlegt. Ein einziger beobachteter Moment reicht damit für die Uhr. Wir lernen die Umläufe erst aus eigenen Fahrten. Daten übernehmen wir nicht, wir messen selbst und belegen in `sources.md`.
- **Fahrt erkennen über den Weg.** Die eigene Position wird etwa jede Sekunde mit den Wegstücken verglichen (≤ 22 Yards, Tempo ±40 %, Richtung). Das läuft nur 600 s nach dem Stehen am Anleger (`Ferry.lua:80-121, 561`).
- **Uhr von Hand stellen.** Rechtsklick auf Karten-Pin oder Listenzeile: "kommt gerade an" oder "legt gerade ab" (`:266-273, 384-390`).
- **Zeiten verfallen mit dem wöchentlichen Server-Neustart**, weil die Schiffe dann neu starten (`:20-37`). Wir verwerfen geteilte Zeiten erst nach 2 Tagen.
- **Anfrage beim Betreten einer Zone mit Anleger** an Gilde, Gruppe und YELL. Antworten kommen nach 1-10 s Zufallsverzögerung, und doppelte Antworten innerhalb von 20 s werden unterdrückt (`:151-180, 597-603`). Wir senden nur beim Login, nach einer Fahrt und wenn die Gruppe wächst.
- **Fremdformate:** Fojji liest das Format von NauticusClassic und das eines weiteren Forever-Addons mit (`:133-257`).
- **Minimap-Symbole** am echten Anleger: im Umkreis von 400 Yards oder in der Zone, mit Countdown. Docken lässt das Symbol leicht wippen, am Rand wird es blass. Der Tooltip zeigt je Ziel "Nach X, legt ab in 0:42", unter 20 s rot (`:342-409, 522-564`). Wir zeigen nur ein Textfenster, solange man am Anleger steht.
- **Weltkarte:** alle Anleger aus den Daten, mit Countdown auf der Zonenkarte und nur Symbolen auf der Kontinentkarte (`:442-505`). Wir zeigen nur gelernte Anleger und nur auf der Zonenkarte.
- **Liste aller Routen** der eigenen Fraktion ("Am Anleger X, legt ab in m:ss", "Nicht erfasst", `:623-718`).
- **Standard:** Fahrplan und Teilen sind an.

Wir sind voraus: Wir zeigen eine Zeile im Tooltip des Transportmeisters und einen Text an seiner Namensplakette. Beide nehmen eigene Beobachtungen vor geteilten Zeiten.

Ticket: LT-649.

### 7.6 Dungeon-Flügel und Instanzläufe
Unsere Seite: `History/InstanceWings.lua`, `Tracking/InstanceCopy.lua`, `History/Instances.lua` und `UI/HistoryTables.lua`. Fojji: `FojjiCore_DungeonJournal/Runs.lua` und `GoldRate.lua`.

- **Flügel ab dem ersten Pull.** Fojji führt je Flügel eine Liste typischer Gegner-NPC-IDs. Es liest sie aus Ziel, Mouseover und Namensplaketten im Kampf, dazu boss1-5 und ENCOUNTER_START (`Runs.lua:101-151`). Wir lernen NPC-IDs erst nach einem Bosskill über UNIT_DIED, dessen GUIDs Forever oft verbirgt. Dafür haben wir mehr Quellen: Eingangsposition, Subzone, LFG-Aktivität und eine Markierung für Mehrdeutiges. Ticket LT-650.
- **Reset an die Gruppe.** Bei INSTANCE_RESET_SUCCESS sendet Fojji an die Gruppe, und alle Mitglieder setzen ihre Bosskills zurück (`Runs.lua:224-236`). Bei uns erfährt es nur der Leiter.
- **Kills ohne GUIDs.** Fojji nimmt den größten von drei Werten (`GoldRate.lua:405-474`). Die XP-Zeilen zählen auch dann, wenn Forever die GUIDs verbirgt.
  - UNIT_DIED zuvor feindlicher GUIDs
  - PARTY_KILL
  - Zahl der XP-Chatzeilen
- **Spalten Gegenstände und Gold** je Lauf, mit Gold/h und dem Wert der Beute (Händlerpreis oder AH-Preis) (`Levelling.lua:1228`). Die Geldzähler haben wir im Datensatz, eine Spalte fehlt.
- **Kleinkram:** Läufe unter 30 s ohne Gold und ohne Kills werden verworfen. Gespeichert werden 200 Läufe, davon nur die letzten 20 mit Gegenstandslisten, und der Verlauf lässt sich leeren.

Wieder-Betreten ist bei beiden gleich gelöst (30 min, dieselbe Kopie); wir können zusätzlich Raids (4 h), Geist-Laufen, /reload und Korrektur-Teilung. Wir sind voraus mit:
- XP und XP/h
- Tode
- Bosse x/y mit Splits
- Ruf, Größe, Reset
- Live-Tracker mit Abstand zur Bestzeit

Ticket: LT-651.

### 7.7 Edit-Modus
Unsere Seite: `LevelTimer_Core/Lib/EditMode.lua`. Fojji: `FojjiCore/Movers.lua`.

Fojji hat zusätzlich:
- **Live-Koordinaten** der gewählten Anzeige in der Leiste ("x N y N", `:65-73`).
- **Abgedunkelter Bildschirm** (0,28) unter dem Raster und ein Fadenkreuz beim Ziehen (`:215-235`).
- **Ende auch bei Ladebildschirm und PLAYER_LEAVING_WORLD**, nicht nur im Kampf (`:374-376`).
- **Beim Ausschalten einer Anzeige** sagt Fojji, wo man sie wieder einschaltet (`:145-151`).

Wir sind deutlich voraus:
- Einrasten am Raster, an der Bildschirmmitte und an anderen Anzeigen (Shift = frei)
- Skalieren per Mausrad
- Rückfrage bei "Alles zurücksetzen"
- Beispielinhalte
- Abgleich mit Blizzards Edit-Modus

Pfeiltasten haben beide. Geringer Wert, kein Ticket; bei Gelegenheit mitnehmen.

---

## 8. Das Einstellungsfenster im Vergleich

### 8.1 Fojjis Einstellungsfenster
Ein eigenes Fenster, Dateien `FojjiCore/Options.lua`, `UIKit.lua`, `Search.lua`, `Profile.lua` und `QoLPage.lua`.

- **Navigation.**
  - Eine feste Seitenleiste links (188 px) enthält Logo, Version, Suchfeld und eine scrollbare Seitenliste.
  - Die Seiten stehen unter Gruppen in Großbuchstaben (Raid Tools, Forever Tools, Settings) und sind darin alphabetisch sortiert (`Options.lua:2184-2280`).
  - Jeder Eintrag hat ein Symbol, einen Akzentbalken und einen Schimmer, wenn er aktiv ist.
  - Unterseiten sind waagerechte Reiter mit animierter Unterstreichung. Was nicht passt, wandert in ein "mehr"-Menü (`UIKit.lua:1976-2213`).
  - Die Komfort-Seite hat eine dritte Ebene: Kategorie-Leiste, Banner und Karten.
  - Im Kopf stehen Seitentitel und Untertitel.
  - Die letzte Seite bleibt gemerkt (`DB.lastTab`).
  - Jede Seite lässt sich in ein eigenes Fenster lösen und wieder andocken (`:2354-2567`).
- **Module.**
  - Eine Seite "Modules" schaltet die Schwester-Addons ein und aus (EnableAddOn/DisableAddOn). Danach erscheint "Wirkt nach Neuladen" mit einem Knopf zum Neuladen (`Options.lua:3781-3822`).
  - Seiten nicht geladener Module fehlen einfach.
- **Gruppierung.**
  - Ein Raster aus Abschnitten. Ein Klick auf den Kopf klappt einen Abschnitt ein, und der Zustand wird gespeichert.
  - Eine Variante zeigt "n an / alles aus" im Kopf (`UIKit.lua:2259-2378`).
  - Ab 760 px Breite gibt es zwei Spalten. Karten im Mauerwerk-Layout ab 900 px.
  - Der **erste Schalter eines Abschnitts schaltet die Zeilen darunter.** Gesperrte Zeilen sind blass, eine unsichtbare Sperre fängt die Klicks ab, und der Tooltip sagt **"Erst „X“ einschalten"** (`UIKit.lua:2623-2667`).
- **Steuerelemente.**
  - Pillen-Schalter mit Animation
  - Regler mit Wert rechts und Mausrad
  - Auswahlliste
  - Segment-Knöpfe
  - Eingabe
  - Farbe (eigener HSV-Wähler)
  - Stepper
  - Stufen-Regler mit benannten Stufen
  - Chips

  Jede Zeile hat das Label links und das Steuerelement rechts. Erklärungen stehen fast nur im Tooltip der ganzen Zeile; Karten tragen einen grauen Untertitel.
- **Vorschau.**
  - Ein "Vorschau / Vorschau beenden"-Umschalter zeigt die echten BG-Fenster mit Beispieldaten. Die Vorschau folgt dem gewählten Schlachtfeld und **endet beim Verlassen der Seite** (`FojjiCore_Battlegrounds/Page.lua:29-37, 148-164, 297`).
  - "Auge"-Knöpfe zeigen eine Anzeige sofort, Test-Knöpfe spielen Sprachausgaben ab.
  - Die Theme-Auswahl färbt live um.
- **Zurücksetzen je Einstellung.**
  - Ein kleines Zurücksetzen-Symbol mit dem Tooltip "Geändert, Klick setzt zurück" erscheint nur, wenn der Wert vom Standard abweicht. **Rechtsklick auf die Zeile** setzt ebenfalls zurück (`UIKit.lua:711-725, 1245-1262`).
  - Einen Knopf je Seite oder "alles zurücksetzen" gibt es nicht.
  - Einstellungen je Schlachtfeld: ein Streifen "Alle | AB | DS | WSG | AV" mit Punkt bei eigenen Werten. Zeilen mit Abweichung zeigen einen Punkt, Rechtsklick übernimmt den Wert von "Alle", und es gibt den Knopf "Alle verwenden" (`Page.lua:21-194`). Das steht in LT-632.
- **Profile.**
  - Eine breite Karte mit Auswahlliste und den Aktionen Neu, Kopieren, Umbenennen und Löschen. Kopieren und Löschen sind ausgegraut, wenn es nur ein Profil gibt.
  - Export ist der Primärknopf, daneben steht Import.
  - Das Kopierfeld ist vorausgewählt und schreibgeschützt. Nach Strg+C zeigt es "Kopiert!" und schließt (`UIKit.lua:1681-1782`).
  - Import geht in zwei Schritten: einfügen, dann den Namen abfragen, vorbelegt mit dem Absender (`Profile.lua:478-492`).
  - Ein Profilwechsel lädt neu.
- **Fenster.**
  - Mindestens 980 x 640, höchstens 1440 x 1080. Eine Seite kann die Mindestgröße anheben, dann wächst das Fenster.
  - Die Größe lässt sich am Griff ziehen und wird gespeichert, die Position nicht (`Options.lua:983-1017, 1262-1332`).
  - Im Kopf stehen Regler für Skalierung und Deckkraft, dazu ein "pixelgenau"-Modus.
  - Ein dünner Scrollbalken verschwindet, wenn nichts zu scrollen ist.
  - Alles wirkt sofort; ein "Neu laden"-Knopf steht im Fuß.
  - Esc schließt. Minimieren macht aus dem Fenster eine kleine Pille.
- **Suche** (`Search.lua`).
  - Jedes Steuerelement meldet sich beim Anlegen selbst an.
  - Treffer am Wortanfang zählen mehr. Beschreibung, Stichwörter und Pfad werden mitdurchsucht.
  - Unscharfe Treffer (Editierdistanz) gibt es erst, wenn es weniger als 3 Treffer gibt.
  - Die Ergebnisse sind **nach Seite gruppiert**, mit hervorgehobenen Trefferbuchstaben, dem Pfad "Reiter · Abschnitt" und der Beschreibung. Es gibt bis zu 30 Treffer.
  - Ein **leeres Feld zeigt die letzten 5 Treffer**.
  - **Tastatur:** hoch und runter (umlaufend), Enter. Das erste Esc leert das Feld, das zweite schließt.
  - Ein Sprung zum Treffer öffnet Seite, Reiter und Abschnitt, scrollt auf etwa 30 % Höhe und lässt den Treffer aufblitzen.
- **Einstiege.**
  - **Kein Eintrag in Blizzards Einstellungen.**
  - `/fc` mit etwa 30 Unterbefehlen, `ToggleOptions(seite)` als Direktlink. Die Hilfe-Seite listet die Befehle.
  - Tastenbelegungen.
  - Minimap: Links öffnet die Einstellungen, Shift+Rechts das Schnellmenü.
- **Sonstiges.**
  - 19 Themes mit Live-Umfärben und ein "Classic"-Look mit Blizzard-Vorlagen. Beim ersten Start wählt man den Look.
  - Im Fuß stehen der Hinweis "/fc öffnet dieses Fenster" und die Knöpfe Neu laden und Schließen.

### 8.2 Unser Einstellungsfenster
Unser Fenster besteht aus `LevelTimer_Core/Lib/OptionsBuilder.lua`, den Reitern in `UI/Options/*.lua` und `BattleTime/UI/Options.lua` (Battle Time allein); die Regeln stehen in `docs/clickdummy/DESIGN.md`.

| Thema | Wir | Fojji | Bewertung |
|---|---|---|---|
| Navigation | 9 Reiter oben, je Reiter eine Seitenleiste mit Unterseiten (2 Ebenen, DESIGN.md) | Seitenleiste mit Gruppen, darunter Reiter, teils eine dritte Ebene | gleichwertig; unsere 2 Ebenen sind die Regel |
| Breite | aus den Texten berechnet (fitWidth), damit fr/es passen | feste Mindestgröße, Seitenleiste 188 px | **wir besser** (Sprachen) |
| Höhe/Größe | Höhe der längsten Seite, höchstens 680 px bzw. 90 % des Bildschirms; Inhalt scrollt; verschiebbar; **Größe nicht ziehbar, Position und letzte Seite nicht gespeichert** | Größe ziehbar und gespeichert, letzte Seite gemerkt | Fojji besser |
| Modus | Schalter "Erweitert": einfache Ansicht blendet seltene Bausteine aus (`advanced`) | nein | **wir besser** |
| Abhängigkeiten | `enabled(db)` graut aus (`requires`, `requiresAll`, `dependent`); **ohne Begründung**, weil EnableMouse(false) auch den Tooltip abschaltet | Sperre mit Tooltip "Erst X einschalten" | Fojji besser |
| Abschnitte | einklappbar (`collapsible`), "?"-Hilfe am Kopf | einklappbar, gespeichert, "n an"-Zähler | Fojji etwas besser |
| Zurücksetzen | Knopf "Standard" je Unterseite mit Rückfrage und "Rückgängig" | je Zeile (Symbol, Rechtsklick) | sich ergänzend; **je Zeile fehlt uns** |
| Tooltips | Pflicht an jedem Baustein in 4 Sprachen (`<LABEL>_TIP`) | an jeder Zeile, nur Englisch plus 5 Sprachen ohne deDE/esES | **wir besser** |
| Vorschau | Knöpfe "Vorschau" (`addFramePreview`, `addPreviewCycle`, `BT_PREVIEW`), zeitlich begrenzt | Umschalter, endet beim Seitenwechsel | Fojji etwas besser |
| Suche | Beschriftung und Tooltip, 10 Treffer mit "Reiter > Unterseite", Sprung, Aufklappen, Hervorheben | wie links plus Wortanfang-Gewichtung, unscharf, gruppiert, Verlauf, Tastatur | Fojji besser (LT-634) |
| Profile | Liste, Speichern, Export/Import, `/lt profile import` | wie links plus "Kopiert!", Name beim Import | ähnlich |
| Schwester-Addons | eigener Reiter Battle Time (wenn ladbar), Goals mit eigenem Fenster (`UI/ExternalOptions.lua`) | Seite "Modules" mit Ein/Aus | Fojji besser |
| Blizzard-Einstellungen | Eintrag unter Esc > Optionen > AddOns mit Knopf (`UI/BlizzardSettings.lua`) | keiner | **wir besser** |
| Einstiege | `/lt`, `/bt`, Rechtsklick auf Anzeige öffnet ihre Seite (`ns.ToggleOptionsPage`), Edit-Modus-Menü, Minimap, Schnellmenü | `/fc …`, Minimap, Tastenbelegung | gleichwertig |
| Assistent | Einrichtungsassistent in Reiter-Reihenfolge (`UI/SetupWizard.lua`) | Look-Wahl beim ersten Start | **wir besser** |
| Live | alles wirkt sofort (`ns.Set`, `RegisterApply`), Sprachwechsel live | sofort, Themes live | gleich |

### 8.3 Verbesserungsvorschläge (priorisiert)
Für jeden Vorschlag gelten unsere Regeln:
- 4 Sprachen
- keine festen Breiten für Text
- Tooltip an jedem Baustein
- der Assistent folgt der Reiter-Reihenfolge
- höchstens 2 Reiter-Ebenen und 2 Spalten
- keine dauerhaften Erklärtexte, stattdessen "?"
- neue Bildschirme zuerst im Clickdummy

Keiner der Vorschläge ändert die Reiter-Reihenfolge, der Assistent bleibt also unberührt.

1. **Zurücksetzen je Einstellung (P1, LT-653).**
   - Was: Eine Zeile mit abweichendem Wert zeigt ein kleines Symbol (Tooltip: "Geändert, Klick setzt zurück"). Rechtsklick auf die Zeile setzt sie zurück. Der Tooltip nennt den Standardwert.
   - Technik: Die Daten sind schon da (`setting` bzw. `reset = { get, set, default }`, wie beim Knopf "Standard").
   - Warum: Heute setzt man eine ganze Unterseite zurück, um einen einzigen Wert zu retten.
   - Regeln: Symbol statt Text, also keine Breitenfrage. Der Tooltip-Text kommt einmal in 4 Sprachen.
2. **Suche auf Fojji-Niveau (P1, LT-634).**
   - Was:
     - Tastatur: hoch und runter, Enter, Esc zweistufig.
     - Treffer nach Reiter gruppiert mit "Reiter · Abschnitt".
     - Trefferbuchstaben hervorgehoben.
     - Wortanfang vor Wortinnerem.
     - Unscharfe Treffer erst, wenn es weniger als 3 gibt.
     - Ein leeres Feld zeigt die letzten 5 Treffer.
     - 30 statt 10 Treffer.
   - Warum: Bei rund 300 Einstellungen ist die Suche der schnellste Weg. Sprung und Hervorhebung haben wir schon.
   - Regeln: Die Zeilenbreite richtet sich nach dem längsten Treffer.
3. **Fenstergröße ziehbar, Größe, Position und letzte Seite merken (P2, LT-654).**
   - Was: Ein Griff unten rechts. Die Mindestgröße kommt wie heute aus fitWidth und der Seitenhöhe, höchstens 1000 x 680 (DESIGN.md "groß"). Gespeichert wird in `db`, damit das Fenster nach /reload am selben Ort und auf derselben Seite öffnet.
   - Warum: Kleine Bildschirme und eine UI-Skalierung von 0,64 brauchen ein anderes Fenster als 1440p.
   - Regeln: Weil die Breite nie unter fitWidth fällt, passen fr/es weiterhin.
4. **Abhängigkeiten erklären (P2, LT-655).**
   - Was: Ausgegraute Bausteine behalten ihren Tooltip und ergänzen "Erst „X“ einschalten". X ist die Beschriftung der ersten nötigen Einstellung aus `requires`/`requiresAll`.
   - Warum: Spieler sehen heute einen grauen Haken und wissen nicht, warum.
   - Regeln: Ein neuer Text mit `%s` in 4 Sprachen (`make locale` prüft den Platzhalter).
5. **"n an" in eingeklappten Abschnitten und Vorschau als Umschalter (P2, LT-655).**
   - Was:
     - Ein eingeklappter Kopf zeigt "n von m an" bzw. "alles aus".
     - Vorschau-Knöpfe werden zu "Vorschau / Vorschau beenden".
     - Die Vorschau endet beim Wechsel von Reiter oder Seite und beim Schließen.
   - Warum: Man sieht den Zustand, ohne aufzuklappen. Vorschauen bleiben nicht hängen.
   - Regeln: Der Zähler ist eine Zahl in Notizfarbe, also keine Breitenfrage.
6. **Seite "Addons" für die Schwester-Addons (P2, LT-656).**
   - Was: Eine Unterseite unter Allgemein mit einem Schalter je Schwester-Addon:
     - Battle Time
     - Goals
     - Archiv
     - später weitere Satelliten

     Jeder Eintrag zeigt den Zustand installiert, geladen oder aus. Nach einer Änderung kommt "Wirkt nach dem Neuladen" mit einem Knopf zum Neuladen.
   - Warum: Mit der Aufteilung in kleine Addons (Abschnitt 9) braucht der Spieler einen Ort, an dem er sieht und steuert, was läuft.
   - Regeln: Die Addon-Namen sind Eigennamen und werden nicht übersetzt. Die API vorher je Flavor in `.cache/wow-ui-source` prüfen.
7. **Profile und Kopierfeld (P3, LT-657).**
   - Was:
     - Das Kopierfeld ist vorausgewählt und schreibgeschützt.
     - Strg+C zeigt "Kopiert!" und schließt.
     - Beim Import wird der Name abgefragt.
     - Kopieren und Löschen sind ausgegraut, wenn es nur ein Profil gibt.
   - Warum: Weniger Fehlbedienung. Das Kopierfeld gilt für alle Export-Stellen (`LevelTimer_Core/Lib/Export.lua`).
8. **Nicht übernehmen.**
   - Die feste Seitenleiste mit 188 px, weil sie eine feste Breite hat.
   - Eine dritte Navigationsebene (Banner und Karten), weil DESIGN.md höchstens 2 Ebenen erlaubt.
   - Graue Untertitel unter jeder Karte, weil keine dauerhaften Erklärtexte im Fenster stehen.
   - Seiten in eigene Fenster lösen, weil das wenig Nutzen bei viel Aufwand bringt.
   - Pillen-Schalter und Animationen, weil sie nur Kosmetik sind und vom Blizzard-Look abweichen.
   - Regler für Skalierung und Deckkraft im Kopf. Kandidaten für später, kein Ticket.

Die Vorschläge gehören unter das Elternticket LT-652. Sie passen zu LT-497 (Standard-Knopf), LT-539 (Scrollbalken, Abhängigkeiten), LT-427 und LT-587 (aufräumen, "Einfach").

---

## 9. Kandidaten für Satelliten-Addons

Hintergrund: Level Time wird in kleine, eigenständige CurseForge-Addons aufgeteilt, Pilot ist Battle Time. Schon geplant sind Travel Time, Quality Time und Dungeon Time. Fojji bündelt dagegen alles unter einem Kern mit Modul-Addons (FojjiCore_*). Für uns zählt, dass jedes Satellit-Addon eine klar eigene Aufgabe hat: Sonst droht wieder ein "Merge Projects" der CurseForge-Moderation (Fair Play, Project Variants).

| Rang | Name (Idee) | Umfang: unsere Module + Fojji-Anregungen | Zielgruppe | Forever | Aufwand | Überschneidung / Risiko |
|---|---|---|---|---|---|---|
| 1 | **Travel Time** (geplant) | Flugzeiten (`Assist/FlightTimer.lua`, `FlightTimes*`, `FlightMap`, `FlightTooltip`), Transporte (`Assist/TransportTimes.lua`, `TransportPaths`, `UI/TransportDisplay.lua`, `TransportWorldMap`), Ruhestein-Hinweis; aus Fojji: Fahrplan mit Minimap-Symbolen, Liste aller Routen, Zeiten beim Zonenbetreten erfragen (7.5) | alle Leveler, Twinks | hoch (Schiffe und Flüge, Forever-Daten) | M (Code vorhanden, Fahrplan-Ausbau L) | gering: eigene Aufgabe "Reisen"; die Flug- und Schiffsdaten müssen nur in einem Addon liegen. Level Time zeigt Reisezeit nur noch über die API |
| 2 | **Group Time** (neu, Name offen) | Gruppensuche-Fenster nur für Forever (`Assist/LFG*.lua`, `UI/LFG*.lua`), Flüstervorlagen, Mitspieler, Einladungs-Info, `GroupJoinStats` | Forever-Spieler, die Dungeongruppen suchen | sehr hoch (Forever-eigene Gruppensuche) | M (Code vorhanden, eigene Daten) | gering: klar abgegrenzt, Fojji hat dafür nichts. Risiko: nur ein Flavor; die Beschreibung muss das ehrlich sagen |
| 3 | **Dungeon Time** (geplant) | Dungeon-Guide, Dungeonquests, Instanz-Tracker und Lauf-Fenster, Instanz-Verlauf, Flügel, Reset-Hinweise, Boss-Beute, Mechanik-Tipps; aus Fojji: Flügel ab dem ersten Pull, Reset an die Gruppe, Gold je Lauf (7.6), Beute-Wunschliste, Clear-Bestenliste | Dungeon-Leveler, Gruppen | hoch | L | **mittel bis hoch**: Der Instanz-Verlauf ist Teil von Level Times Historie (Datenübergabe wie LT-614 nötig). Das Addon muss sichtbar mehr können als der Level-Time-Reiter, sonst droht "Merge". Größte Überschneidung mit Fojjis DungeonJournal |
| 4 | **Quality Time** (geplant) | Komfort-Automatik (`Assist/QuestAutomation`, `AutoAccept`, `Merchant`, `Mail`, `Looting`, `Chat*`, `Camera`, `SkipDialogs`, `HideFrames` …); Vorbild ist Fojjis QoL-Seite | alle | mittel | M | mittel: Komfort-Addons gibt es viele (Leatrix Plus). Ohne klares Profil ("Leveling-Komfort") wirkt es beliebig. Kaum Datenüberschneidung |
| 5 | **Quest Time** (neu) | Quest-Hilfen (`QuestMarks`, `QuestTargets`, `QuestArrow`, `QuestMap`, `QuestBlocklist`, `QuestLeftovers`, `QuestMobs`, Dungeonquest-Hinweise ohne Guide) | Leveler | hoch | L | hoch: Questie dominiert. Die Questdaten hängen an Level Times Statistik (QuestCounter, QuestMobs). Als Satellit nur, wenn die Daten sauber trennbar sind |
| 6 | **Split Time** (neu) | Speedrun-Ordner (`Speedrun/*`: Splits, FriendRace, LiveSplit-Export, RunCheck, Rekorde); aus Fojji: Dungeon-Speedrun-Timer mit Splits je Boss, vom Leiter synchronisiert (FojjiCore_Speedrun) | Speedrunner, Streamer | mittel | M | hoch: Level-Zeiten sind Level Times Kern. Ein eigenes Addon nur für Dungeon-Splits wäre klarer abgegrenzt als eines für Level-Splits |
| 7 | **Craft Time** (neu) | Berufs-Cooldowns (`Assist/ProfessionCooldowns.lua`), Lehrer-Erinnerung, Reagenzien, alte Zauberränge (`OldSpellRanks`, `TrainAll`); aus Fojji: Cooldowns über Charaktere, Gildenrezepte, Ränge mit Kosten (FojjiCore_Professions, _SpellRanks) | Twinks, Handwerker | mittel | M-L (viel neu) | gering bei der Überschneidung, aber heute zu wenig Inhalt; erst mit den Fojji-Ideen eigenständig |

Nicht empfohlen: Für BiS, Codex, Games und RaidTools hat unser Code keine Grundlage. Sie liegen weit weg vom Kern "Zeit und Statistik" und würden das Profil verwässern.

**Reihenfolge:** Travel Time zuerst, weil es klar abgegrenzt ist und der Code fertig ist. Danach Group Time, eine reine Forever-Nische ohne Überschneidung. Dungeon Time erst, wenn die Datenübergabe aus der Historie (Muster LT-614) für Battle Time erprobt ist. Für jedes Satellit-Addon gilt die Regel aus dem Pilot: einzeln einreichen, auf die Moderation warten, eigener Name, eigenes Symbol, eigene Beschreibung.
