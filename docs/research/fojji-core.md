# Fojji Core vs. Level Time / Battle Time: Analyse und Paritäts-Lücken

Stand: 2026-12-08. Untersucht: `D:\Games\World of Warcraft\_forever_\Interface\AddOns\FojjiCore*` (v4.0.94), Vergleich mit dem Repo `wow-statistics` (Branch v4.0).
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
| Restzeit zum Betreten mit Ton bei 10 s (Battle Time allein) | ja | nur Level Time (ReadyTimer, ohne Ton?) | S | P2 |
| Geistheiler-Wellen-Timer | ja | nein | S | P2 |
| Warteschlangen-Balken mit Schätzung | Balken | Text | S | P3 |
| Start-Countdown als Balken, Blizzard-Countdown ausblenden | ja | Text im Kopf | S | P3 |
| Vorschau-Modus mit Beispieldaten | ja | nein | M | P2 |
| AV-Generäle mit Gesundheit | ja | nein | M | P2 |
| Zahnrad/Rechtsklick-Menü am Fenster | ja | nein | M | P2 |
| Einklappbares BG-Fenster | ja | nein | S | P2 |
| Gemeinsamer Comm-Bus im Core | ja | je Modul eigenes Protokoll | M | P2 |
| Eigene BG-Karte (HUD) mit Pins und Mitspielern | ja | nein (Overlay auf Blizzard-Karte) | L | P3 |
| Gegnerteam-Liste mit Gesundheit und Klick-Anvisieren | ja | nein | L | P3 |
| Gilden-Warteschlange | ja | nein | M | P3 |
| Einstellungen je Schlachtfeld | ja | nein | M | P3 |
| Fallback-Definition für unbekannte BGs (Eroberungszeit) | ja | teilweise | S | P3 |
| Shift+Tab-Rangliste | nein | **ja** | - | (wir voraus) |
| Historie sortierbar, Detail, Schaden/Heilung/Marken/Ruf | einfach | **ja** | - | (wir voraus) |
| Marken-Zähler mit Rate | nein | **ja** | - | (wir voraus) |
| Eroberungszeiten im Chat teilen | nein | **ja** | - | (wir voraus) |
| Timer auf Blizzards Welt- und BG-Karte | nein | **ja** | - | (wir voraus) |
| Einstellungssuche: Fuzzy, Sprung, Aufblitzen, Verlauf | ja | einfach | M | P3 |
| Mismatch-Warnung mit Handlungsanweisung | ja | still | S | P2 |
| Profil-Export ohne Positionen, Beschädigung prüfen | ja | prüfen | S | P3 |
| Edit-Modus: Raster, Pfeiltasten | ja | prüfen | S | P3 |
| Dungeon: Flügel-Erkennung über NPC-IDs | ja | prüfen | S | P3 |
| Dungeon: Kill-Quelle LOOT_OPENED/GetLootSourceInfo | ja | prüfen | S | P3 |
| Dungeon: Boss erneut > 60 s = neue Kopie | ja | InstanceCopy (zoneUID) | S | P3 |
| Beute-Wunschliste mit Alarm | ja | nein | M | P3 |
| Gruppen-/Gilden-XP-Balken | ja | nein (FriendRace nur Level-Zeiten) | M | P3 |
| Clear-Zeiten-Bestenliste in der Gilde | ja | nein | L | P3 |
| Schiffs/Zeppelin-Fahrplan | ja | Transport-Daten vorhanden (`Assist/TransportTimes.lua`) | - | prüfen |
| Routen auf Dungeonkarten zeichnen | ja | nein | L | P3 |

Offene Prüfpunkte, bevor Tickets entstehen: Liefert Forever `GetAreaPOISecondsLeft` in DS/AB? (Unser Log sagt für AV nein, Fojji fragt es trotzdem ab.) Sind die `CHAT_MSG_BG_SYSTEM_*`-Texte in Forever lesbar (nicht secret)? Wie lauten die Widget-IDs bzw. -Typen der DS-Punktanzeige? Wie lange dauert die DS-Eroberung wirklich? Diese Fragen gehören als DebugLog-Checks in `LevelTimer_DataExtractor/Debug/DebugChecks.lua`.
