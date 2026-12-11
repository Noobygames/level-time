# Schlachtfeld-Addons und Einstellungsfenster: Recherche und Diff

Stand: 2026-12-09, Branch v4.5 (nach v4.4.0). Drei Teile, je aus eigener Recherche:

1. **Fojji Core:** Wie Fojji jeden Datenpunkt der Schlachtfelder bezieht, verglichen mit Battle Time.
2. **Andere Schlachtfeld-Addons:** Capping, BattleGroundEnemies, REFlex, BG Timers, Forever BG, WSGForever, Battleground Targets Forever und rbgs.io. Für jedes Addon: Datenquellen, ob es in Forever funktioniert, und eine Diff-Matrix.
3. **Einstellungsfenster:** Warum die Fenster anderer Addons (Fojji, ElvUI, BigWigs, DBM, Blizzard, …) besser aussehen. Verglichen werden ihre Screenshots, unser Klickdummy und unser echtes Fenster.

Ergänzend: `docs/research/fojji-core.md` (Fojji gesamt, §4/§7/§8), `docs/research/foreverauras.md` (Techniken für geheime Werte, Cooldown Time).
Fremder Code wurde nur gelesen und nichts übernommen. Alle Angaben, ob Werte in Forever geheim sind, stammen aus der Forever-Doku (`.cache/wow-ui-source/forever`) und aus fremdem Code. Was nur im Spiel zu klären ist, steht als Prüfung (`LT<n>.bg.*`) im jeweiligen Teil.

## Kurzfassung

### Daten: wo wir hinter Fojji und den anderen liegen

- **Abfrage statt Ereignis:** Kartenpunkte und Punkte-Widgets lesen wir nur im Sekundentakt. Fojji liest höchstens 0,15 s nach `AREA_POIS_UPDATED` bzw. `UPDATE_UI_WIDGET` neu ein. Dadurch starten Angriffe ohne Ansage bis zu 1 s zu spät, und gelernte Zeiten und Raten liegen um bis zu 1 s je Probe daneben (im AB 8–30 %).
- **`BattlegroundStatus.Points()`:**
  - Die Funktion hat keinen Zwischenspeicher, aber Nebenwirkungen.
  - Fünf bis sechs Stellen fragen sie jede Sekunde ab, und das Ergebnis hängt davon ab, wer zuerst fragt.
  - Lösung: genau ein Lesedurchgang je Änderung, alle anderen lesen den gespeicherten Zustand.
- **Flaggen:** Uns fehlt fast alles außer der Position.
  - Es fehlen der Name des Trägers, die Ereignisse aufgenommen/fallen gelassen/zurückgebracht, der Rückkehr-Timer und die gelernte Zeit bis zum Zurücksetzen.
  - Fallen gelassene Flagge ohne Chat: Das Widget „x/3“ meldet `state == 2`, solange getragen wird (Forever BG).
  - Leben der Flaggenträger: Die Träger beider Seiten stehen in Forever-Schlachtfeldern als `arena1` und `arena2` bereit (WSGForever). Ihr Leben lässt sich ungelesen als Balken anzeigen. Ein Hinweis „unter 50 %“ ist über eine Stufenkurve möglich.
- **Ansagen:** Wir werten nur „greift an“ aus. „Eingenommen“ und „verteidigt“ wären ein genaues Ende der Eroberung, „Die Schlacht hat begonnen“ ein Ersatz für den Countdown.
- **Karte:** Uns fehlen die Punkte der Mitspieler (`UnitPositionFrame`, laut Doku in Forever vorhanden) und eine schlanke Gegnerliste mit Leben, die nur sichtbare Gegner zeigt.
- **Herold im Alteractal:** `CHAT_MSG_MONSTER_YELL` ist laut Doku in Forever `SecretInChatMessagingLockdown`, im Match also wohl ausgefallen. Der Kommentar in `BattlegroundAnnounce.lua` ist korrigiert (Commit 595c4ef2).
- **Neue Ideen aus den anderen Addons:**
  - Balken für den AV-Buff ab Minute 20
  - Wiederbelebungswellen je Friedhof
  - „Ihr könnt 1 Basis verlieren“
  - Partien bis Ehrfürchtig
  - Flaggen-Eroberungen und -Rückholungen im Verlauf (`GetBattlefieldStatData`)
  - eine allgemeine Widget-Suche statt fester IDs

### Daten: wo wir vorn liegen

- Mehrsprachigkeit: Fojji erkennt Knotennamen, Darkspear Islands und Warteschlangen-Schlüssel nur auf Englisch.
- Der Angriffsbeginn übersteht bei uns `/reload`.
- Gelernte Werte als Median, AV-Verstärkung, Klassenverteilung, Marken, Ehre, Verlauf mit Endstand.

### Nicht übernehmen

- Kampflog: hat in Forever `HasRestrictions`.
- Leben als Zahl oder über Addon-Nachrichten: Capping und BattleGroundEnemies haben das selbst abgeschaltet.
- Vergleiche mit englischen Texten.
- BattleGroundEnemies in vollem Umfang: Zauber, Schmuckstücke und Ziele der Gegner sind in Forever geheim.

### Widersprüche zwischen Doku und Praxis (im Spiel prüfen)

- **Rangliste:** `C_PvP.GetScoreInfo` ist laut Doku im Match `SecretInActivePvPMatch`. Trotzdem lesen zwei Forever-Addons mitten im Match Namen.
- **BG-Chat:** Laut Doku ist `CHAT_MSG_BG_SYSTEM_*` nicht gesperrt. Einige Forever-Addons behandeln ihn trotzdem als manchmal geheim.
- **Vorschlag:** In der Debug-Probe `C_RestrictedActions.GetAddOnRestrictionState` für Kampf, PvP-Match und Chat mitschreiben.

### Einstellungsfenster: warum die anderen besser aussehen

Die Unterschiede liegen fast nur noch im Aussehen. Funktional sind die Punkte 1–5 aus `fojji-core.md` §8.3 umgesetzt.

1. **Keine Schrift-Hierarchie:** Bei uns ist alles 12 pt Friz. Abschnittskopf und Slider-Beschriftung sind gleich formatiert, beide in Gold. Fojji nutzt 19/14/13/11,5/10 pt, Blizzard setzt Abschnittsköpfe auf 16 pt.
2. **Zwei Stile gemischt:** Checkbox, Slider, Eingabefeld und das rote X stammen aus Blizzard-Texturen, die Knöpfe sind flach und dunkelblau. Die anderen bleiben bei einem einzigen Stil.
3. **Das echte Fenster verletzt unser eigenes `DESIGN.md`, der Klickdummy kaum:**
   - Zeilen 26 statt 32 px, Knöpfe 22 statt 28/32 px, Abschnittsabstand 8 statt 16 px.
   - Das Classic-Theme ist dunkelblau und goldbraun, die Design-Tokens sind neutral schwarz mit `#555`.
   - Die Navigation ist umgekehrt: Seiten oben als Reiter, Unterseiten in der Seitenleiste.
4. **Keine Gruppierung, alles auf volle Breite:**
   - Abschnitte sind nur durch eine 1-px-Linie getrennt. Die anderen nutzen Gruppenkästen (ElvUI, DBM) oder Tonstufen (Fojji).
   - Slider und Knöpfe gehen bei uns über die ganze Breite. Blizzard begrenzt Slider auf 250 px, ElvUI nutzt Zellen von etwa 170 px.
5. **Unruhe:**
   - Auf einer Seite gibt es drei verschiedene Anordnungen von Beschriftung und Steuerelement, ohne gemeinsame Ausrichtungsspalte.
   - Jeder Reiter trägt ein buntes Zaubersymbol.
   - Kurze Seiten sind zu etwa 60 % leer.
   - Das Fenster hat eine Alpha von 0,95, die Spielwelt scheint durch.

**Schnelle Verbesserungen (P1, etwa ein Tag, nur Konstanten):**
- Abschnittskopf auf 16 pt
- Slider-Beschriftungen weiß
- Abstände auf das 4/8/16-Raster
- Slider höchstens 280 px breit
- Knöpfe so breit wie ihr Text
- Alpha 1
- inaktive Symbole entsättigt

**Offene Entscheidungen:**
1. Soll das Einstellungsfenster immer den neutralen Look aus `DESIGN.md` bekommen, oder soll `DESIGN.md` auf das klassische Dunkelblau wechseln? Eine Änderung an `Theme.DEFAULT` trifft alle HUDs.
2. Soll die Navigation dem Klickdummy folgen (Seiten in der Seitenleiste)? Das revidiert `fojji-core.md` §8.3.8.

---


## Fojji Core: Datenschicht der Schlachtfelder im Vergleich zu Battle Time (Teil 1)

Stand: 2026-12-09, Branch v4.5 (nach LT-595/598/599/602/617-621/626/630). Fojji: `FojjiCore_Battlegrounds` 4.1.0 (`.toc` 16001, nur Forever) und `FojjiCore/Messages.lua`. Alle Fojji-Dateien wurden ganz gelesen: Init, Match, Run, Enemies, Bars, Queue, Hud, Chart, Log, Page. `Log.lua` ab Zeile 61 und `Page.lua` enthalten nur UI und keine weiteren Datenabfragen (per grep geprüft). Fojjis Forever-Backend (`FojjiCore/Forever/*.lua`) enthält keinen Schlachtfeld-Code.

Diese Analyse baut auf `docs/research/fojji-core.md` §4/§7 auf. Dort stand v4.3; die überholten Zeilen dieser Abschnitte sind am Ende von Abschnitt 1 aufgeführt.

**Pfade.** Fojji-Dateien stehen ohne Präfix (`Match.lua:46` = `FojjiCore_Battlegrounds/Match.lua`). Unsere Dateien beginnen mit `BT/` (= `BattleTime/`). `LT/` steht für Level-Time-Dateien im Repo-Wurzelverzeichnis, `Core/` für `LevelTimer_Core/`. Die Blizzard-Doku wird als `Doc/<Datei>:<Zeile>` zitiert und meint `.cache/wow-ui-source/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated/`.

**Geheim-Spalte** (nur verifizierte Flags, wörtlich zitiert):
- **ja**: Die Doku setzt ein Secret-Flag auf Rückgabe oder Ereignis.
- **nein**: Die Funktion ist dokumentiert und hat außer `SecretArguments` keine Flags.
- **n.d.**: Legacy-Global, nicht in der generierten Doku. Ob der Wert geheim sein kann, ist damit unbekannt, nicht "nicht geheim".

---

### 1. Datenpunkt-Tabelle

| # | Datenpunkt | Fojji: Quelle (Datei:Zeile) | Fojji: Verarbeitung | Forever-Geheimstatus (verifiziert) | Unsere Umsetzung | Urteil |
|---|---|---|---|---|---|---|
| 1 | **Warteschlange: Wartezeit/Schätzung** | `GetBattlefieldStatus(i)`, `GetBattlefieldTimeWaited`, `GetBattlefieldEstimatedWaitTime` für i = 1..min(8, `GetMaxBattlefieldID`) (`Bars.lua:49-84`, `Queue.lua:66-91`) | Werte in ms, /1000. Der Balken zählt ab `began = now - waited` selbst hoch. Abfrage im 1-s-Takt des Treibers (`Run.lua:180-186`) und bei `UPDATE_BATTLEFIELD_STATUS` (`Run.lua:360-365`). Im Schlachtfeld ausgeblendet (`Bars.lua:71`). Jede Abfrage läuft über pcall (`BG.Ask`, `Init.lua:364-371`). | n.d. (alle Legacy-Globals) | `BT/Assist/BattlegroundStatus.lua:221-252`. Prüft zusätzlich `suspend` (5. Rückgabe, `:235`), überfällig mit "+" (`BT/UI/QueueBar.lua:40`) | **wir besser** (Sperre wird beachtet, überfällig markiert); Daten gleich |
| 2 | **Einlass bereit (Restzeit)** | `GetBattlefieldPortExpiration(i)` bei Status "confirm" (`Bars.lua:55-70`) | Gesamtlänge = erste gesehene Restzeit. Ton `SOUNDKIT.MAP_PING` einmal bei ≤ 10 s, je Index gemerkt (`:66-69`). Zeit unter 10 s rot (`:340`) | n.d. | `BattlegroundStatus.lua:228-234` (Gesamtlänge = größte gesehene Restzeit), Ton einmal bei ≤ 10 s je Name (`BT/UI/BattlegroundDisplay.lua:332-341`). Mit Level Time zusätzlich `LT/Assist/ReadyTimer.lua:38-41` | **gleich** |
| 3 | **Match-Zustand / Start-Countdown** | `START_TIMER` (`Run.lua:391-392`): nimmt timeRemaining und totalTime, **wertet timerType nicht aus**. Rückfall Chat: vor "begun" die erste Zahl einer BG-Zeile mit "minute"/"second" oder heuristisch 1/2 → Minuten, 10..120 → Sekunden (`Match.lua:502-511`). Beginn aus der Wortliste `begun` (`Init.lua:599`, `Match.lua:497-500`). Kein `C_PvP.GetActiveMatchState` | `S.startAt` und `startTotal`. Blizzards Countdown wird über einen Hook auf TimerTracker sofort auf Alpha 0 gesetzt (`Bars.lua:88-106`), für **jeden** START_TIMER-Typ | START_TIMER: nein (`Doc/WorldStateInfoDocumentation.lua:42`, Payload timerType, timeRemaining, totalTime). `GetActiveMatchState`: nein (`Doc/PvpInfoDocumentation.lua:135`). Chatzeilen siehe #22 | `BattlegroundStatus.lua:268-286` (MatchState), `:819-823` (START_TIMER, nur `timerType == 0`), `BT/UI/GameStartTimer.lua:1-5` (Alpha 0 nur für PvPBeginTimer, Spielerzähler bleiben) | **gemischt.** Wir sind sauberer: Typfilter, Match-State; Fojji blendet auch `/countdown` (Typ 2, `Doc/TimerConstantsDocumentation.lua:6`) aus und misst ihn als Startzeit. Fojji hat den Chat-Rückfall, falls START_TIMER ausbleibt, **wir nicht** (ungeprüft, ob Forever START_TIMER sendet, siehe §3 H3) |
| 4 | **Spieldauer** | `C_PvP.GetActiveMatchDuration`, sonst `GetBattlefieldInstanceRunTime()/1000`, sonst `GetTime() - Betreten` (`Match.lua:537-543`) | dreistufiger Rückfall | `GetActiveMatchDuration`: nein (`Doc/PvpInfoDocumentation.lua:126`). RunTime: n.d. | nur `GetActiveMatchDuration` (`BattlegroundStatus.lua:289-293`) | **Fojji besser** (Rückfall). Für uns relevant in **Era**: dort fehlt `GetActiveMatchDuration`, Blizzard nutzt `GetBattlefieldInstanceRunTime` (`classic_era/.../Blizzard_FrameXML/Vanilla/WorldStateFrame.lua`) |
| 5 | **Teampunktzahl** | `C_UIWidgetManager.GetTopCenterWidgetSetID` → `GetAllWidgetsBySetID`. DoubleStatusBar: links = Allianz, rechts = Horde, `leftBarMax` ≥ 100 = Ziel (nur DS, `goalFromBar`). Sonst IconAndText "(%d+)/(%d+)" oder StatusBar `barValue`, sortiert nach `orderIndex` (`Match.lua:272-308`) | Gelesen alle 2 s oder **sofort nach `UPDATE_UI_WIDGET`** (`readSoon`, `Run.lua:384`, verarbeitet beim nächsten 0,15-s-Takt `:203-204`). `tick()` merkt `tickAt` (Zeit des letzten Anstiegs, `Match.lua:242-270`) | nein: Funktionen `Doc/UIWidgetManagerDocumentation.lua:10/139/184/382/487`, Strukturen `:1426/1509/1788/2072` ohne Flags | `BattlegroundStatus.lua:318-345` (gleiche Logik ohne StatusBar-Typ), Abfrage nur im 1-s-Takt | **gleich**, Fojji etwas breiter (StatusBar 2) und **ereignisgesteuert** (siehe #19) |
| 6 | **AV-Verstärkung** | wird von `ReadScore` mitgelesen (IconAndText "n/m"), im AV aber nicht angezeigt: Die Leiste zeigt nur Türme und Friedhöfe (`Hud.lua:254-258`). Landet als Endstand im Log | – | nein (wie #5) | `BattlegroundStatus.lua:350-367` (erste Zahl je Textwidget), angezeigt über `ShownScores` `:379-383` | **wir besser** (wir zeigen sie). Wortlaut in Forever ungeprüft (LT595.bg.widgets) |
| 7 | **Knotenzustand/Besitzer/umkämpft** | `C_AreaPoiInfo.GetAreaPOIForMap(map)` + `GetAreaPOIInfo` (`Match.lua:182-224`). Zustand aus `textureIndex` über eine globale Tabelle `BG.POI` (`Init.lua:574-585`): 1/8 neutral, 2/13 Horde, 3/15 Allianz, 4/9 Allianz greift an, 12/14 Horde greift an, 6/55 zerstört, Basen 16/21/26/31/36 +0..4. Zweitquelle: **englischer** Beschreibungstext ("destroyed", "conflict/contested", "controlled" + Fraktionswort, "neutral/uncontrolled", `Match.lua:200-208`). Knotenzuordnung: Cache `byPoi[id]`, sonst exakter Name, sonst längster Name als ganzes Wort, sonst Position (< 0,0002², **nur bei leerem Namen**). Unbekannte BGs bekommen neue Knoten (`:152-180`). Das Feld `poi` in `BG.Defs` (`Init.lua:506-510`) wird **nirgends gelesen** (grep `.poi`: keine Treffer). | Zustandsmaschine je Knoten: `Assault`, `Hold`, `Burn`, `Neutral` (`Match.lua:46-88`). Türme und Friedhöfe behalten beim Angriff den Besitzer (`:49`). Ein Turm, der an die Gegenseite fällt, gilt als zerstört (`:67`). Mehrere Karten-IDs werden durchprobiert, bis Knoten erkannt sind, die ID wird gelernt (`Run.lua:224-253`) | nein: `Doc/AreaPoiInfoDocumentation.lua:10` (nur SecretArguments), `:25` `MayReturnNothing`, Struktur `AreaPOIInfo` `:154` ohne Flags | `BattlegroundStatus.lua:630-697`: generisch je POI, ohne Knotendefinitionen. `CONTESTED_ICONS` `:462-470`, `BASE_HELD_ICONS`/`HELD_ICONS` `:473-483`, `Holder` `:800-806`, `Standing` `:775-796`. Nur `C_Map.GetBestMapForUnit` (`:612-615`) | **gemischt.** Wir sind sprachunabhängig, weil wir keine Namenszuordnung brauchen; Fojjis Namen, Beschreibungsparser und BG-Erkennung sind **nur Englisch** (siehe #13). Fojji ist robuster bei falscher Karten-ID (probiert und lernt). Indizes für Basen/AV identisch (Fojji 16..40 = unsere 17-40) |
| 8 | **Eroberungs-Timer + Startquelle** | `GetAreaPOISecondsLeft(id)`, wenn > 0. Sonst Start aus der **Ansage** (exakt, `Match.lua:478-495` → `Assault(..., exact)`). Sonst das erste Sehen des POI, beim ersten Lesen nach Betreten/Reload als `loose` markiert (`:56-57`, Anzeige "<m:ss", `Chart.lua:276`). Dauer: gelernt oder Standard (`:41-43`). Abgelaufene Uhr ohne Signal: Der Angreifer bekommt den Knoten nach 4 s (`M.Expire`, `:107-116`) | Start wird nicht über /reload gerettet | `GetAreaPOISecondsLeft`: nein, `MayReturnNothing` (`Doc/AreaPoiInfoDocumentation.lua:42`). Laut unserem Debug-Log liefert Forever dort nil (`BattlegroundStatus.lua:453-454`) | `BattlegroundStatus.lua:545-591`. Reihenfolge: Ansage (Fenster 10 s) → gemerkter Start über /reload (`db.bgAssaultStarts`, `:524-533`) → erstes Sehen (`approx`, "~"). Abfrage 1 s (`:758-763`) | **wir besser** (Start überlebt /reload; Fenster gegen falsche Zuordnung). Fojjis `Expire`-Annahme (Angreifer gewinnt) kann bei verpasster Verteidigung falsch sein; wir brauchen sie nicht, weil der POI die Wahrheit liefert. **Aber:** Ohne Ansage erkennen wir den Start bis zu 1 s zu spät (kein AREA_POIS_UPDATED, siehe #19) |
| 9 | **Gelernte Eroberungszeit** | `Match.lua:65-74`. Lernt nur, wenn Beginn **und** Ende exakt aus dem Chat kommen (Ende ist exakt nur über "taken/defend", `:489-490`; POI-Ende ruft `Hold` ohne `exact`, `:216`). Fenster 0,7-1,4 × Standard. Gleitender Mittelwert 50/50, 0,1 s gerundet | – | – | `BT/Tracking/BattlegroundLearned.lua:67-83`: Beginn exakt (Ansage oder Reload-Start) + Ende über POI-Besitzwechsel (`BattlegroundStatus.lua:598-609`). Median der letzten 7, gilt ab 3 Proben (`BattlegroundLearned.lua:21-25, 41-52`). Fenster 0,7-1,4 × erwartet, bei nur angenommener Zeit 5-600 s | **wir besser** (Median statt EMA, mehr Proben, weil das POI-Ende reicht). Unser Ende hat bis zu 1 s Fehler durch Polling |
| 10 | **Punkte-Rate je gehaltener Basis (gelernt)** | `Match.lua:242-270`: Rate = Zuwachs / (jetzt − tickAt), nur wenn sich die gehaltenen Basen seit dem letzten Anstieg nicht geändert haben, 0,05-80/s, Median der letzten 7 ab 3 Proben, gespeichert in `db.learned.pace` | `tickAt` hat ~0,15-s-Auflösung dank `UPDATE_UI_WIDGET` → readSoon | – | `BattlegroundStatus.lua:737-756` + `BattlegroundLearned.lua:86-99` (gleiche Regeln) | **gleich in der Logik**, **Fojji genauer in der Messung**: Wir pollen im 1-s-Takt, `tickAt` hat bis zu 1 s Fehler. Bei AB (10 Punkte / 3-12 s) sind das 8-30 % je Probe; der Median dämpft das nur |
| 11 | **Siegprognose** | `Match.lua:314-361`: Ereignissimulation über laufende Eroberungen, Endstand auf 10er-Schritte (AB) gerundet, "braucht N Basen". Wird jede Sekunde neu berechnet (`Hud.lua:543-545`) | Raten gelernt, sonst `Defs.pace` (`Init.lua:504, 517`) | – | `BT/Assist/BattlegroundForecast.lua:41-83` (Predict, rein und getestet), `:87-104` (Current), Tabelle `:18-21` (Werte von Fojji übernommen) | **gleich**; unser `need` blendet sich aus, wenn die Basen schon gehalten werden (`:70`) |
| 12 | **Flaggenträger, Flaggenzustand, Flaggen-Reset** | Allein aus **Chatansagen** (`Match.lua:431-474`). Wortlisten pickup/drop/back/capture/reset (`Init.lua:590-594`, reset nur Englisch). Träger = **längster Ranglistenname** als ganzes Wort in der Zeile (`Match.lua:398-404`), sonst englische Muster "by X"/"^X has" (`:434`). Zustände home/held/down/away; Captures zählen `S.caps`. Rückfall: Arena-Einheiten `arena1/2` (Flaggenträger-Frames) über `SeenCarrier` (`Match.lua:529-535`, `Enemies.lua:151`). Eigener Träger: Gesundheit über `FriendUnit` (raid/party per Name, `Enemies.lua:195-205`, `Hud.lua:388`). Reset nach Capture: `flagBackAt = now + FlagTime()`; die Zeit wird gelernt (Capture → "placed at their bases", 4-90 s, `Match.lua:436-444`). Sicherheitsnetz: `away` → `home` nach flagBackAt + Spanne + 10 s (`Run.lua:195-198`) | Gesundheit nur über eigene Einheiten (#15) | Chat BG_SYSTEM: Ereignis ohne Flag, Feld `text` ohne `NeverSecret` (`Doc/ChatInfoDocumentation.lua:864/891/918`). `ARENA_OPPONENT_UPDATE`: nein (`Doc/PvpInfoDocumentation.lua:1273`) | **nur Positionen** (`BT/UI/BattlegroundMap.lua:131-154`); kein Träger, kein Zustand, kein Reset-Timer, keine Capture-Zählung | **fehlt bei uns** (Träger, Zustand, Reset-Balken, gelernte Reset-Zeit) |
| 13 | **Flaggenpositionen** | `GetNumBattlefieldFlagPositions` + `C_PvP.GetBattlefieldFlagPosition(i, map)`, höchstens 4 (`Chart.lua:516-528`). Seite aus dem 3. Rückgabewert über `BG.Lower(token)` mit "alliance"/"horde" | Laut Doku ist `flagTexture` eine **Zahl** (`Doc/PvpInfoDocumentation.lua:264`, Returns uiPosx, uiPosy nilable, flagTexture number). `BG.Lower` gibt für Nicht-Strings "" zurück (`Init.lua:378-381`), daher **ist die Seite immer "C" (amber)**. Doku-abgeleitet, im Spiel nicht beobachtet | nein (nur SecretArguments) | `BattlegroundMap.lua:131-154`: `SetTexture(flagTexture)` (Datei-ID), also die richtige Fraktionsflagge wie Blizzards `BattlefieldFlagDataProvider.lua:43` | **wir besser** (richtige Flaggen-Grafik); Daten gleich. In-Game: LT599.bg.flag |
| 14 | **Spielerpositionen (Teamkarte)** | `CreateFrame("UnitPositionFrame")` mit `AddUnit(unit, tex, w, h, r, g, b, a, sublevel, rotation)` für raid/party und den Spieler (`Chart.lua:436-472`): **Der Client zeichnet**, Addon-Code liest keine Positionen. Rückfall `C_Map.GetPlayerMapPosition(map, unit)` + `GetPlayerFacing` (`:537-554`). Hover: `GetMouseOverUnits` (`:576-598`) | Einheitenlisten je Gruppengröße gecacht (`:419-432`) | `UnitPositionFrame` vorhanden (`Doc/FrameAPIUnitPositionFrameDocumentation.lua`, Blizzard nutzt es in `Blizzard_SharedMapDataProviders/GroupMembersDataProvider.lua`). `GetPlayerMapPosition`: nein (`Doc/MapDocumentation.lua:436`) | keine | **fehlt bei uns** |
| 15 | **Gegnerliste + Gesundheit** | Liste aus der Rangliste (#16). Gesundheit nur aus **eigenen** Einheiten mit Rang: target 6, focus/nameplate 5, mouseover/arena 4 (`Enemies.lua:68-73`). Zuordnung Einheit → Spieler über Vor- und Nachnamen (`Init.lua:394-434`), nochmals geprüft vor jedem Zeichnen (`Enemies.lua:377-381`). Ereignisse: TARGET/FOCUS/MOUSEOVER/NAME_PLATE_*/ARENA_OPPONENT_UPDATE/UNIT_HEALTH (`Run.lua:395-405`) + 1-s-Sweep inkl. `C_NamePlate.GetNamePlates` für Plaketten von vor dem Listen (`Enemies.lua:167-187`). Zeichnen: `UnitHealth`/`UnitHealthMax` **ungelesen** in `SetMinMaxValues`/`SetValue`; Prozent über `UnitHealthPercent(unit, false, CurveConstants.ScaleTo100)` → `SetFormattedText` (`:26-45`). Letzter Wert bleibt gedimmt `keepSeen` s stehen (`:394-396`, `RepaintHealth` `:49-55`). Klick zum Anvisieren: SecureActionButton mit `/targetexact Name`, nur außerhalb des Kampfs umgebaut (`:452-492`) | | `UnitHealth`: `SecretReturns` (`Doc/UnitDocumentation.lua:1525`). `UnitHealthMax`: `SecretWhenUnitHealthMaxRestricted` (`:1471`). `UnitHealthPercent`: `SecretWhenCurveSecret` + `SecretReturns` (`:1505`). `UnitName`: `SecretWhenUnitNameIdentityRestricted` (`:2488`). `UnitGUID`: `SecretWhenUnitIdentityRestricted` (`:1240`). `UNIT_HEALTH`: nein (`:4317`). Fojji hält trotzdem einen Lesepfad für lesbare Werte (`Enemies.lua:32-37`) | keine (nur Prüfung LT603.bg.enemy) | **fehlt bei uns** |
| 16 | **Rangliste** | `C_PvP.GetScoreInfo(i)`, sonst `GetBattlefieldScore(i)` (`Match.lua:364-395`), Zahlen nur über `num()` (geheim → nil). Gelesen bei `UPDATE_BATTLEFIELD_SCORE`; `RequestBattlefieldScoreData` alle 10 s im Schlachtfeld (`Run.lua:200`) und bei `PVP_MATCH_COMPLETE` (`:389`). Eigene Zeile über den Namen (`:387`) | Einträge nach `NameKey` (ganzer Name, `Init.lua:386-390`) | `GetScoreInfo`/`GetScoreInfoByPlayerGuid`: `SecretInActivePvPMatch` (`Doc/PvpInfoDocumentation.lua:716/732`). In `PVPScoreInfo` (`:1855`) sind name, faction, raceName, className, classToken, honorLevel `NeverSecret`; guid, killingBlows, honorableKills, deaths, honorGained, damageDone, healingDone nicht | `BT/UI/BattlegroundOverview.lua:167-184` (Anzeige nur über SetText, Sortierung nativ), eigene Zeile über die GUID (`BattlegroundStatus.lua:392-440`). Request nur bei offener Übersicht (`Overview.lua:553, 633-636`) | **wir besser** (Anzeige, GUID-Abgleich). **Fojji besser** beim Nachladen: kein periodisches Request und keins bei Match-Ende in unserem Verlauf (`BT/Tracking/BattlegroundHistory.lua:181-184`) |
| 17 | **Klassenverteilung** | keine (Gegnerliste nur nach Klasse sortiert, `Enemies.lua:325-328`) | – | classToken/faction `NeverSecret` | `Overview.lua:129, 172-180` | **fehlt bei Fojji** |
| 18 | **Bosse (AV-Generäle)** | `Enemies.lua:116-134`: NPC-ID aus `UnitGUID` (Typ ≠ Player), sonst englischer Namensteil. Einheiten wie #15, inkl. Plaketten-Sweep. Gesundheit `PaintHealth` (`Hud.lua:473-477`), sonst `keepSeen` gedimmt | ereignisgesteuert + 1-s-Sweep | wie #15 | `BT/Assist/BattlegroundBosses.lua:38-92`: gleiche Erkennung, Werte nur gemerkt und durchgereicht, Abfrage 0,5 s, Plaketten über Ereignisse (`:119-125`) | **gleich.** Fojji fängt beim Sweep Plaketten von vor dem Listen ein (`Enemies.lua:175-181`), wir nicht (nach /reload erst mit dem nächsten NAME_PLATE_UNIT_ADDED) |
| 19 | **Aktualisierungstakt** | Treiber-OnUpdate mit STEP 0,15 s (`Run.lua:9-16, 213-219`), nur sichtbar, wenn etwas läuft. POI und Widgets alle 2 s **und sofort nach `AREA_POIS_UPDATED`/`UPDATE_UI_WIDGET`** (`Run.lua:384, 199, 203-204`). Chat sofort | Dirty-Flags `M.dirty`/`rosterDirty`. **Ein** Zustandsobjekt `S`, nur in Match.lua beschrieben | `AREA_POIS_UPDATED`: nein (`Doc/AreaPoiInfoDocumentation.lua:144`). `UPDATE_UI_WIDGET`: nein (`Doc/UIWidgetManagerDocumentation.lua:609`) | reines Polling: `ns.Every(1)` in Status (`BattlegroundStatus.lua:702, 758-763`), Alarm (`BattlegroundAlarm.lua:20, 37-46`), Karte (`BT/UI/BattlegroundMapHud.lua:92`), Anzeige, Kartenzeiten, Übersicht. **`Points()` ist nicht gecacht** und wird je Sekunde mehrfach aufgerufen (Status-Poll, Alarm, `Standing`, `BaseState`, Karte, Übersicht), jeweils mit Seiteneffekten (Angriffs-Records, `finishAssault`) | **Fojji besser** (ereignisgesteuert, eine Lesestelle) |
| 20 | **Ehre** | `honorGained` der eigenen Ranglistenzeile beim Ende (`Log.lua:22`) | während der Partie geheim (#16) | #16 | Verlauf `BattlegroundHistory.lua:48-55` (füllt bei späteren Score-Updates nach), dazu `LT/Tracking/HonorCounter.lua:22, 43` (Währungsänderung) | **wir besser** |
| 21 | **Marken** | nur das Symbol: `C_Item.GetItemIconByID` (Mark-IDs `Init.lua:158-183`) | – | `GetItemIconByID`: nein | Anzahl je BG, Zuwachs, Rate (`BT/Assist/BattlegroundMarks.lua:30-37, 102`) | **fehlt bei Fojji** |
| 22 | **Gewinner / Endstand** | `GetBattlefieldWinner()`: 0 = H, 1 = A, andere Zahl = Unentschieden (`Match.lua:522-526`). `Finish` bei UBS, UBSc, PVP_MATCH_COMPLETE und im 1-s-Takt (`Run.lua:201, 365, 387, 390`): Rangliste + Widgets lesen, Log (`Match.lua:551-561`). Flaggen-BG: Endstand Widget, sonst `caps` aus dem Chat (`:545-549`) | Doppelte Buchung: gleiches BG + Ergebnis < 300 s (`Log.lua:25-26`) | `GetBattlefieldWinner`: n.d. Nicht genutzt von beiden: `C_PvP.GetActiveMatchWinner` (nein, `Doc/PvpInfoDocumentation.lua:144`; Blizzard `PVPMatchResults.lua:23-33` mit `PVP_MATCH_DRAW`) | `BattlegroundHistory.lua:57-76` (Unentschieden seit v4.4), Buchung über matchId + Reload-Fenster (`:93-100`), Endstand `fillTeamScores` | **gleich** (unsere Einmal-Buchung ist robuster). Fojji hat den Capture-Rückfall für WSG, wenn das Widget fehlt |
| 23 | **Geistheiler-Welle** | `GetAreaSpiritHealerTime()`, nur wenn tot (`Bars.lua:123-128`), Balkenlänge max(30, Wert). Gelesen 1 s + PLAYER_DEAD/ALIVE/UNGHOST (`Run.lua:366-367`) | | nein (`Doc/PlayerScriptDocumentation.lua:201`; das `SecretWhenUnitStatsRestricted` darunter gehört zu GetArmorPenetration) | `BattlegroundStatus.lua:256-263` (30 s Länge) | **gleich** (Fojji reagiert sofort auf Tod/Wiederbelebung, wir im Sekundentakt) |
| 24 | **Gilden-/Freundes-Warteschlange (Comm)** | `Queue.lua`: Thema `BGQ` "1;KLASSE;KEY:sek,!KEY:rest,+KEY:0,-KEY:0" (`:107-125`). Senden 2 s nach einer Änderung, alle 75 s erneut, Pop sofort (`:238-278`), Betreten/Ablehnen über einen Hook auf `AcceptBattlefieldPort` sofort (`:282-297`). Nicht in Instanzen, **auch im Kampf** (`:46-50, 304`). Empfang: nur GUILD, Einträge max. 60, verfallen nach 180 s, Offline-Text `ERR_FRIEND_OFFLINE_S` als Muster (`:200-211`). Bus `Messages.lua`: 230-Byte-Teile, 0,3 s Abstand, wiederholt bei Throttle/GeneralError bis 20 Versuche, wartet bei `InChatMessagingLockdown`, verwirft die Schlange im Schlachtfeld (`Messages.lua:9, 45-50, 59-89`), Mehrteiler werden zusammengesetzt, GUILD-Mehrteiler im Raid ignoriert (`:181-219`). BG-Schlüssel nur über **englische** Namen (`Queue.lua:53-62`) | | `CHAT_MSG_ADDON`: nein (`Doc/ChatInfoDocumentation.lua:800`). `CHAT_MSG_SYSTEM`: `SecretInChatMessagingLockdown` (`:2451`) | `BT/Assist/BattlegroundGroupQueue.lua` (gleiche Konstanten `:32-40`, Empfang `:112-171`, nicht im Kampf `:269-272`, Hook `:359-360`); Bus `Core/Lib/Comm.lua:16-17, 33, 95-101`; Fojji-Format übersetzt `Core/Lib/CommFojji.lua`; Schlüssel in 4 Sprachen `Core/Lib/QueueMessage.lua:22-41` | **wir besser** (Freunde per Flüstern, lokalisierte Schlüssel, Fojji-kompatibel) |
| 25 | **Schlachtfeld-Erkennung** | `IsInInstance()` == "pvp", dann Instanz-ID (AB 529, WSG 489, AV 30), gelernte Karten-ID, sonst **englische** Wörter in Instanz-, Zonen- und aktivem Warteschlangennamen (`Run.lua:255-279`). Unbekannte BGs → `OtherDef` | | `IsInInstance`, `GetInstanceInfo`: nein (`Doc/InstanceDocumentation.lua:169/102`) | Instanz-ID (AV/AB, `BattlegroundStatus.lua:485, 507-512`), sonst `QueueMessage.KeyFor` in 4 Sprachen | **wir besser.** Bei Fojji fällt DS auf nicht-englischen Clients durch: keine Instanz-ID; die Karten-ID wird erst nach erkannten Knoten gelernt, die wiederum englische Namen brauchen (`Run.lua:237-246`, `Match.lua:155-161`) |
| 26 | **Ansagen allgemein (Chat-Parsing)** | Wortlisten je Ereignis in 5-9 Sprachen (`Init.lua:589-600`; reset nur Englisch). Knoten = längster Knotenname oder Alias (`said = "mine"` für AB Gold Mine, `Init.lua:507`) als ganzes Wort (`Match.lua:118-141`). Fraktion = genau ein Fraktionswort, sonst Kanal (`:481-485`). Auswertung: assault/burn/defend/taken/flag/begun/Countdown (`:478-512`) | | BG_SYSTEM: kein Flag. `CHAT_MSG_MONSTER_YELL` (AV-Herold): `SecretInChatMessagingLockdown` (`Doc/ChatInfoDocumentation.lua:1979`) | `BT/Assist/BattlegroundAnnounce.lua`: nur **Angriff** (Stämme in en/de/fr/es `:20`), Ziel = längster POI-Name des Clients als ganzes Wort (`:62-72`) | **gemischt.** Unsere Namen kommen aus dem Client (Sprache passt immer), Fojjis sind englisch fest. Fojji wertet mehr Ereignisse aus und kennt den "mine"-Alias, wir haben keinen Alias |

**Überholte Zeilen in `fojji-core.md` §4/§7 (Stand v4.3):**
- "Keine Chatzeilen" ist überholt: `BattlegroundAnnounce.lua` (LT-618).
- "DS und WSG fehlen" stimmt nur noch halb: DS hat 60 s, angenommen (`BattlegroundStatus.lua:487-489`); WSG bleibt ohne Eroberungszeit.
- "Fojji liest die Widgets aus, wir nicht" ist überholt: `TeamScores`/`Reinforcements` (LT-595).
- "Sieg-Prognose: nein" ist überholt: `BattlegroundForecast.lua` (LT-619).
- "Selbstkalibrierung: feste Konstanten" ist überholt: `BattlegroundLearned.lua` (LT-621).
- "AV-Generäle: nein" ist überholt: `BattlegroundBosses.lua` (LT-626).
- "Eigene BG-Karte: nein" ist überholt: `BattlegroundMap.lua`/`MapHud.lua` (LT-630).
- "Flaggenträger: nein" ist überholt, soweit es die Positionen betrifft (LT-599); Träger und Zustand fehlen weiter.
- "Geistheiler fehlt" ist überholt: `SpiritHealerSeconds`.
- "Restzeit Betreten nicht in Battle Time allein" ist überholt: Ton in `BattlegroundDisplay.lua:332-341`.
- "Einstellungen je BG: nein" ist überholt (LT-632).
- "Vorschau: nein" ist überholt: `/bt preview`.
- "Unentschieden/Endstand fehlen" ist überholt (LT-620).

---

### 2. Bemerkenswerte Techniken bei Fojji

1. **Ereignis als Auslöser, Lesen im Takt.** `AREA_POIS_UPDATED` und `UPDATE_UI_WIDGET` setzen nur `M.readSoon` (`Run.lua:384`). Gelesen wird beim nächsten 0,15-s-Takt (`:203-204`). Das bündelt Ereignisstürme und hält trotzdem eine Latenz unter 0,2 s; als Netz dient ein 2-s-Grundtakt (`:199`).
2. **Eine Wahrheit pro Partie.** Das Zustandsobjekt `S` (`Match.lua:14-35`) wird nur von `ReadNodes`, `ReadScore`, `ReadRoster` und `Line` beschrieben. UI-Teile lesen nur. Dirty-Flags steuern volles Neuzeichnen gegenüber leichten `Tick`s (`Run.lua:119-150`).
3. **Mehrere Quellen pro Zustand mit Rangfolge.** Ein Knoten wird vom POI-Index, vom Beschreibungstext und von der Chat-Ansage beschrieben (`Match.lua:197-219, 483-494`). Flaggen kommen aus dem Chat, ersatzweise aus Arena-Einheiten (`:529-535`); das Netz aus Zeitablauf und Spanne steht in `Run.lua:195-198`. Für die Gesundheit gilt eine Rangfolge der Einheiten (`Enemies.lua:68-99`).
4. **Unsicherheit wird markiert statt versteckt.** `nd.loose` erscheint als "<m:ss" mit dem Tooltip "Under m:ss left" (`Chart.lua:189, 276`), `rough` als "~" am Flaggenbalken (`Bars.lua:132, 300`).
5. **Lernen mit Plausibilitätsfenster.** Gelernt werden Eroberungszeit (0,7-1,4×), Punkte-Rate (0,05-80/s, Median aus 7) und Flaggen-Reset (4-90 s), außerdem die **Karten-ID je BG** (`Run.lua:242`). Die Karten-ID ist ein Trick, den wir nicht haben: `GetBestMapForUnit` kann die Zone draußen liefern, darum probiert Fojji die Kandidaten durch (`Run.lua:222-231`).
6. **pcall um jede Spiel-API** über `BG.Ask` (`Init.lua:364-371`): Das Ergebnis ist nil, wenn der Aufruf fehlschlägt oder der erste Rückgabewert geheim ist. Dazu prüft `BG.Plain` jeden gelesenen Wert (`:357-361`). Nachteil: Ein geheimer erster Rückgabewert verwirft auch lesbare weitere.
7. **Geheime Gesundheit ungelesen durchreichen**, mit `ExponentialEaseOut` beim Wechsel derselben Einheit (`Enemies.lua:19-25`). Der letzte Wert wird als opakes Objekt gemerkt und gedimmt erneut gezeichnet (`:49-55`).
8. **Spielername ohne Muster.** Der längste Ranglistenname, der als ganzes Wort in der Zeile steht, ist der Akteur (`Match.lua:398-404`). Das ist satzstellungs- und sprachunabhängig, solange die Rangliste geladen ist.
9. **Die Zuordnung Einheit → Spieler wird vor jedem Zeichnen neu geprüft** (`Enemies.lua:377-381`), weil Plakettentoken wandern.
10. **Der Client zeichnet die Mitspieler** (`UnitPositionFrame`, `Chart.lua:436-472`). Damit bleibt die Frage nach geheimen Positionen außen vor; der eigene Lesepfad ist nur Rückfall.
11. **Secure-Ebene getrennt** (`Enemies.lua:428-492`): Änderungen im Kampf werden zurückgestellt (`E.pending`) und bei `PLAYER_REGEN_ENABLED` nachgeholt (`Run.lua:368-378`).
12. **Comm-Bus-Disziplin** (`Messages.lua`): Vor dem Senden werden noch nicht gestartete Teile desselben Themas verworfen (nur der neueste Stand zählt, `:103-106`). Fojji wertet `Enum.SendAddonMessageResult` aus und wartet bei `InChatMessagingLockdown`; im Schlachtfeld wird die Schlange geleert.
13. **Schwächen.**
    - Lokalisierung: Knotennamen, Beschreibungsparser, BG-Erkennung, Gilden-Schlüssel und "reset" sind englisch.
    - Das `poi`-Feld wird nie gelesen.
    - START_TIMER wird ohne Typfilter ausgewertet.
    - Die Flaggenseite wird aus einer Zahl als String abgeleitet (doku-abgeleitet).
    - `Expire` nimmt an, dass der Angreifer gewinnt.

---

### 3. Konkrete Lücken bei uns, die Fojji besser macht

#### Aus dem Quelltext bestätigt

| # | Lücke | Fojji-Vorbild | Behebung bei uns |
|---|---|---|---|
| B1 | **Kein ereignisgesteuertes Lesen.** POI und Widgets werden nur jede Sekunde abgefragt. Ein Angriffsbeginn ohne Ansage kommt bis zu 1 s zu spät; das Ende einer gelernten Eroberung und `tickAt` der Punkte-Rate haben bis zu 1 s Fehler | `Run.lua:384, 199, 203-204` | In `BT/Assist/BattlegroundStatus.lua` über `ns.NewEventGroup` auf `AREA_POIS_UPDATED` und `UPDATE_UI_WIDGET` hören (beide ohne Secret-Flags). Nur ein Flag "dirty" setzen und das Lesen per `C_Timer.After(0, …)` oder im nächsten Takt bündeln; `ns.Every(1)` bleibt als Netz. `observePace` (`:737-756`) bekommt den Zeitpunkt aus dem Ereignis |
| B2 | **`Points()` ohne Cache, mit Seiteneffekten**, je Sekunde von 5-6 Verbrauchern aufgerufen (Status-Poll, Alarm, `Standing`, `BaseState`, Karte, Anzeige, Übersicht). Das kostet CPU, und `finishAssault` und `assaults` hängen davon ab, wer zuerst fragt | ein Zustandsobjekt, eine Lesestelle (`Match.lua:182-224`) | In `BattlegroundStatus.lua` einen Lesedurchlauf `refreshPoints()` einführen (vom Poll oder B1 ausgelöst), der `cachedPoints` setzt. `Points()` gibt nur noch den Cache zurück (wie die gecachten Getter nach CLAUDE.md, nicht verändern) |
| B3 | **Flaggenzustand und Träger fehlen** (WSG, DS). Es fehlen: Träger, aufgenommen/fallen gelassen/zurück, Captures als Rückfall-Spielstand, Rückkehr-Balken, gelernte Reset-Zeit. Wir zeigen nur Positionen | `Match.lua:398-474, 529-535`, `Init.lua:590-594`, `Bars.lua:130-135` | Neues Modul `BT/Assist/BattlegroundFlags.lua`: BG_SYSTEM-Zeilen über die bestehende Ansage-Pipeline (`BattlegroundAnnounce.lua` um Flaggenwortstämme in 4 Sprachen erweitern). Träger = längster Ranglistenname (Felder name/faction/classToken sind `NeverSecret`); Rückfall `arena1/2` über `ARENA_OPPONENT_UPDATE`; Reset-Zeit in `BattlegroundLearned` (neue Kategorie `flagReset`). Wortlaut je Sprache über eine neue DebugLog-Prüfung (z.B. `LT6xx.bg.flagLines`) einsammeln, nicht raten |
| B4 | **Keine Teamkarte** (Mitspieler-Punkte) | `Chart.lua:436-472` (`UnitPositionFrame`, Rückfall `GetPlayerMapPosition`) | In `BT/UI/BattlegroundMap.lua` einen `UnitPositionFrame` auf `map.canvas`, `AddUnit` für `raid1..n` + `player`, alles in pcall wie Fojji; ein Stub-Eintrag für `UnitPositionFrame` in `tests/stub/*.lua`. Existenz in Forever ist doku-belegt (`Doc/FrameAPIUnitPositionFrameDocumentation.lua`) |
| B5 | **Keine Gegnerliste mit Gesundheit und Anvisieren** | `Enemies.lua` komplett | Eigenes Ticket; Technik übernehmen: Rangfolge der Einheiten, Neuprüfung vor dem Zeichnen, `UnitHealthPercent(…, CurveConstants.ScaleTo100)` → `SetFormattedText`, Secure-Ebene getrennt. Unsere `BattlegroundBosses.lua` hat die Hälfte der Technik schon |
| B6 | **Ansagen nur für Angriffe.** "eingenommen/verteidigt/zerstört" und "Schlacht hat begonnen" werden nicht genutzt | `Match.lua:486-500` | `BattlegroundAnnounce.Parse` um die Ereignisarten taken/defend/burn/begun erweitern. "taken/defend" liefern ein exaktes Ende für `BattlegroundLearned.RecordCapture` (unabhängig vom 1-s-Poll); "begun" ist ein Rückfall für den Match-Beginn |
| B7 | **Spieldauer ohne Rückfall** (Era: `GetActiveMatchDuration` fehlt) | `Match.lua:537-543` | `BattlegroundStatus.Duration` (`:289-293`) bekommt den Rückfall `GetBattlefieldInstanceRunTime()/1000` (in Era von Blizzard genutzt). Global-Guard und luacheck `read_globals` |
| B8 | **Rangliste wird am Ende nicht angefordert**; unser Verlauf liest `OwnScore` ohne `RequestBattlefieldScoreData` | `Run.lua:200, 389` | In `BT/Tracking/BattlegroundHistory.lua:183` bei `PVP_MATCH_COMPLETE` zuerst `RequestBattlefieldScoreData()`, das folgende `UPDATE_BATTLEFIELD_SCORE` füllt nach (der Mechanismus besteht schon) |
| B9 | **Nur eine Karten-ID** (`GetBestMapForUnit`). Falls sie die Zone draußen liefert, gibt es keine Ziele | `Run.lua:222-253` (Kandidaten + gelernte ID) | In `BattlegroundStatus.MapID` bei leerer POI-Liste die gelernte ID (`db.bgLearned.mapID[key]`) versuchen und sie lernen, sobald POIs kommen |
| B10 | **Plaketten von vor dem Listen** werden in `BattlegroundBosses` nicht erfasst (nach /reload) | `Enemies.lua:175-181` | Im `scan()` (`BattlegroundBosses.lua:85-92`) einmal `C_NamePlate.GetNamePlates()` einlesen (`Doc/NamePlateDocumentation.lua:36`, ohne Flags), oder über `ns.NamePlates.Active()` laut CLAUDE.md |
| B11 | **Geistheiler/Einlass reagieren nur im Sekundentakt** auf Tod oder Wiederbelebung | `Run.lua:366-367` | Klein: `PLAYER_DEAD`/`PLAYER_ALIVE`/`PLAYER_UNGHOST` lösen ein sofortiges Neuzeichnen der Anzeige aus |

#### Hypothesen (im Spiel zu prüfen, nicht aus dem Quelltext belegbar)

| # | Vermutung | Bestehende Prüfung | Folge, wenn sie stimmt |
|---|---|---|---|
| H1 | Die AB-Ansage nennt "the mine" statt des POI-Namens "Gold Mine"; dann trifft unsere Namenssuche nicht. Fojji hat dafür den Alias `said = "mine"` (`Init.lua:507`) | LT618.bg.announce (zeigt Wortlaut + `pointNames`) | Eine Alias-Tabelle (POI-Name → Ansagewort, je Sprache) in `BattlegroundAnnounce.lua` |
| H2 | Darkspear Islands nutzt andere `textureIndex`-Werte als `CONTESTED_ICONS`/`BASE_HELD_ICONS`. Fojji gibt DS keine Indizes und verlässt sich auf den Beschreibungstext | LT617.bg.ds (dumpt textureIndex, description, atlasName) | Ohne Treffer gibt es für DS weder Timer noch gehaltene Basen, und die Prognose ist falsch. Dann DS-Indizes ergänzen, ersatzweise `atlasName` auswerten |
| H3 | Forever sendet `START_TIMER` im Schlachtfeld nicht oder spät; Fojji hat den Chat-Rückfall (`Match.lua:502-511`) | LT592.bg.status | Countdown-Rückfall aus BG_SYSTEM_NEUTRAL (Zahl + "Minute/Sekunde"-Stämme in 4 Sprachen) |
| H4 | `C_PvP.GetBattlefieldFlagPosition` liefert im Kampf lesbare Werte (doku: keine Flags) | LT599.bg.flag | – |
| H5 | Fojjis Flaggen sind immer amber, weil `flagTexture` eine Zahl ist (doku-abgeleitet, `Doc/PvpInfoDocumentation.lua:264`) | – (Fojji-Fehler, nur Info) | – |
| H6 | Der AV-Herold (`CHAT_MSG_MONSTER_YELL`) ist bei `InChatMessagingLockdown` geheim (`Doc/ChatInfoDocumentation.lua:1979`). Ob das im Schlachtfeld greift, ist offen | LT618.bg.announce | AV-Angriffe fielen dann auf das erste Sehen zurück ("~") |

---

## Schlachtfeld-Addons im Vergleich (Teil 2: andere Addons außer Fojji)

Stand: 2026-12-09. Repo `wow-statistics`, Branch v4.5. Untersucht wurden 8 Addons mit öffentlichem Quelltext. Sie wurden lokal geklont und nur gelesen, nichts davon wurde ausgeführt. Fojji steht in `docs/research/fojji-core.md`; die Fojji-Spalte unten stammt aus dessen Abschnitten 4.2 und 6.
Pfade der Fremd-Addons sind relativ zu ihrem Repo-Root, Blizzard-Doku relativ zu `.cache/wow-ui-source/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated/` (kurz `Doc/`). Es werden nur Techniken beschrieben, kein Code und keine ID-Tabellen übernommen.

Nicht analysiert: BGAlert/Battleground Alerts, PvPTimer, Spy, das originale "Battleground Targets" und BlitzFramesTwo (Basis von BTF). Gründe: kein öffentliches Repo gefunden oder keine Forever-Fassung. Der Fokus lag auf den Forever-Addons, die 2026 entstanden sind. Gesucht wurde nur über `gh search repos`; WebSearch, CurseForge und Wago blieben ungenutzt, reine CurseForge-Addons fehlen also. Ebenfalls nicht analysiert: Hugin, Nephilist und WSG-Flaggenträger-Addons wie WSGFlagCarriers/FlagCarrier (kein Repo gefunden).

---

### 0. Forever-API-Fakten, die alles Weitere entscheiden (verifiziert in der Forever-Doku)

| API / Ereignis | Forever-Flag | Datei:Zeile |
|---|---|---|
| `C_PvP.GetScoreInfo`, `GetScoreInfoByPlayerGuid` | `SecretInActivePvPMatch` ("secret, wenn PvP-Match-Restriktionen aktiv sind") | `Doc/PvpInfoDocumentation.lua:717-735`, Prädikat `Doc/SecretPredicatesDocumentation.lua:60-62` |
| Wann die Restriktion gilt | `Enum.AddOnRestrictionType.PvPMatch = 3` ("in active and incomplete PvP match"), `Chat = 5`; Abfrage `C_RestrictedActions.IsAddOnRestrictionActive(type)` / `GetAddOnRestrictionState` | `Doc/RestrictedActionsConstantsDocumentation.lua:26-31`, `Doc/RestrictedActionsDocumentation.lua:29-67` |
| `UnitHealth` | `SecretReturns`; Unit-Typ `UnitTokenPvPRestrictedForAddOns` | `Doc/UnitDocumentation.lua:1526-1533` |
| `UnitHealthPercent` | `SecretReturns`, `SecretWhenCurveSecret` (mit Kurve als Balken/Text nutzbar, ungelesen) | `Doc/UnitDocumentation.lua:1506-1509` |
| `COMBAT_LOG_EVENT_UNFILTERED` | `HasRestrictions` (Getter heißt in Forever `C_CombatLog.GetCurrentEventInfo`, der alte Name ist nur ein Alias in `Blizzard_DeprecatedCombatLog`) | `Doc/CombatLogDocumentation.lua:132-133` |
| `UNIT_DIED` | `SecretWhenUnitIdentityRestricted` | `Doc/UnitDocumentation.lua:4226` |
| `CHAT_MSG_MONSTER_YELL`, `CHAT_MSG_RAID_BOSS_EMOTE` | `SecretInChatMessagingLockdown` (gilt laut Prädikat auch im PvP-Match) | `Doc/ChatInfoDocumentation.lua:1982-1983`, `:2259` |
| `CHAT_MSG_BG_SYSTEM_ALLIANCE/HORDE/NEUTRAL` | **kein** Ereignis-Flag. Das Feld `text` hat aber kein `NeverSecret`, die Metafelder schon | `Doc/ChatInfoDocumentation.lua:867, 894-911, 921` |
| `C_ChatInfo.SendAddonMessage` | `SecretArguments = "NotAllowed"`; Sperre über `C_ChatInfo.InChatMessagingLockdown()` | `Doc/ChatInfoDocumentation.lua:516-518`, `:293-299` |
| `C_AreaPoiInfo.*`, `C_UIWidgetManager.GetDoubleStatusBar/DoubleStateIconRow/IconAndText…`, `C_PvP.GetBattlefieldFlagPosition`, `C_PvP.GetActiveMatchState/Duration` | kein Secret-Flag in der Doku, weder an der Funktion noch an Feldern der Rückgabe-Strukturen (nur `SecretArguments = "AllowedWhenUntainted"`; Match-Funktionen ganz ohne Flag) | `Doc/AreaPoiInfoDocumentation.lua:11-55`, `Doc/UIWidgetManagerDocumentation.lua:125-185`, `Doc/PvpInfoDocumentation.lua:127-140, 263-283` |
| Secure-Makro (`macrotext`) | vorhanden in Forevers SecureTemplates | `Blizzard_FrameXML/SecureTemplates.lua:459` |

**Zwei Widersprüche zwischen Doku und Praxis. Beide offen lassen und im Spiel prüfen:**

1. **Rangliste im laufenden Match.** Laut Doku ist sie secret. BTF liest trotzdem Namen und Fraktion jedes Spielers im Match und schreibt, die Namen würden "secret, wenn ein Match endet" (`BattlegroundTargetsForever/Map/Map.lua:130-134, 522-524`). WSGForever liest die Rangliste ebenfalls (`Core.lua:163-168`). Zwei Erklärungen sind möglich: Die Restriktion `PvPMatch` ist nicht die ganze Partie über aktiv, oder die Werte sind nur im Kampf secret (unsere Notiz: Forever macht Werte im Kampf auch in der offenen Welt secret). Prüfen lässt sich das, indem man `C_RestrictedActions.GetAddOnRestrictionState` für Combat (0), PvPMatch (3) und Chat (5) über eine Partie loggt. Unsere Sonde loggt bisher nur `chat` und `map` (`LevelTimer_DataExtractor/Debug/DebugProbes.lua:388-389`).
2. **Schlachtfeld-Chat (`CHAT_MSG_BG_SYSTEM_*`).** Die Doku setzt kein Flag, und Capping (aktiv gepflegt, Commit 2026-11-27) parst diesen Chat in Forever für Flaggen-Respawn (`Modules/WarsongGulchTwinPeaks.lua:13-18`, `Modules/DarkspearIslands.lua:11-15`). Andere behandeln ihn als geheim: ForeverBG liest ihn bewusst nie (`Battlegrounds.lua:1-2`, README "touching breaks chat window"), BGTimers fängt "text hidden by the client" ab und weicht auf die Karte aus (`BGTimers.lua:3331-3345`), WSGForever schreibt "flag messages can reach addons hidden" (`Carriers.lua:215-218`). Sehr wahrscheinlich ist der Text **manchmal** secret. Unser Check `LT618.bg.announce` muss das klären.

**Befund für uns (ohne Code-Änderung):** Der Kopf von `BattleTime/Assist/BattlegroundAnnounce.lua:5-7` sagt, laut Blizzards Doku hätten "diese Chatereignisse keine geheimen Werte". Für `CHAT_MSG_MONSTER_YELL` (den Herold im Alteractal) stimmt das nicht: Das Ereignis trägt `SecretInChatMessagingLockdown`. Die Quelle ist im Match also wahrscheinlich tot. Abgesichert ist das, weil `IsSecret` geprüft wird (`:63, :79`), aber Kommentar und Erwartung sind falsch.

---

### 1. Übersicht

| Addon | Quelle / Lizenz | Clients | Kernfunktionen | Datenquellen | Forever-tauglich? |
|---|---|---|---|---|---|
| **Capping** (BigWigsMods) | github.com/BigWigsMods/Capping, `X-License: All Rights Reserved` (Forken erlaubt, `Capping.toc:24`) | alle, auch 16001 (`Capping.toc:1`); Forever lädt den Retail-Zweig `Core.lua` | Balken: Warteschlange, Einlass, Start, Eroberung, Flaggen-Respawn, Siegprognose, AV-NPC-Buffs, Torhüter-HP (deaktiviert) | Kartenpunkte (Symbolwechsel), Widgets, BG-Chat, Addon-Comm, Gossip | **ja** (Forever explizit: DSI-Modul, AB-Prognose nach Forever-Ticks, AV-Buff-Balken) |
| **BattleGroundEnemies** (Bullsei) | github.com/BullseiWoWAddons/BattleGroundEnemies, keine Lizenzdatei | Retail plus Classic-Varianten (11505 … 50500), **kein 16001**; letzter Commit 2025-08-18 | Gegner-/Verbündeten-Rahmen: HP, Cast, Auren, DR, Trinket, Racial, Ziel-Zähler, Objekt-Träger, Respawn | Rangliste (Polling), Units (Arena, Nameplates, Ziele), Kampflog, Auren | **nein**: Kampflog, `UnitHealth`-Lesen und Rangliste sind in Forever eingeschränkt |
| **REFlex** | github.com/AcidWeb/REFlex, All Rights Reserved | nur Retail (`REFlex.toc:1` 120005) | BG-/Arena-Verlauf mit voller Rangliste, Rating, Statistiken | Rangliste bei `PVP_MATCH_COMPLETE` | Technik ja (Ende der Partie), Addon nein |
| **BG Timers** (msherman123) | github.com/msherman123/BGTimers, MIT | nur Forever (16001) | WSG/AB/AV-Timer, AB-Siegzeit, AV-Bosse, Verlauf, Mini-Ansicht im Kampf | Kartenpunkte (Text plus gelernte Symbole), BG-/Monster-Chat, `UnitHealth` | ja, defensiv (pcall, Fallback auf die Karte) |
| **Forever BG** (vanities) | github.com/vanities/ForeverBG, MIT | nur Forever | "Win Math" (Basen nötig), Rez-Wellen je Friedhof, AV-Buffs um 20:00, Spiele bis Ehrfürchtig, Balken | Widgets (generischer Scan), Kartenpunkte, Flaggenpositionen, Ruf, **kein Chat** | ja, bewusst chatfrei |
| **WSGForever** (lichuu) | github.com/lichuu/WSGForever, MIT | nur Forever | Flaggenträger mit HP, Drop/Spawn-Countdown, "EFC low"-Banner, Gegnerliste, Callout-Leiste, Rez-Timer, Verlauf, "Time Elapsed" | Arena-Units (Träger), Widgets, Rangliste, BG-Chat (vorsichtig), secure Makros, Addon-Comm (Version) | ja (stärkste Secret-Techniken) |
| **Battleground Targets Forever** (Butthurtx) | github.com/Butthurtx/BattlegroundTargetsForever, keine Lizenzdatei (basiert auf BlitzFramesTwo) | nur Forever | Gegner-/Freund-Leisten, eigene Raidframes, Nameplate-Auren, Duellmodus, Flaggen-Uhr | Rangliste, Nameplates/Units, Widget 1640 | ja (640 `issecretvalue`-Stellen) |
| **rbgs.io** (gallardoS) | github.com/gallardoS/addon.rbgs.io, MIT | Forever plus TBC-Toc | Match-Erfassung für die Ranglisten-Plattform rbgs.io (Upload per Companion-App) | Rangliste plus Stat-Spalten bei Matchende | ja (nur Ende-Daten) |

---

### 2. Die Addons im Detail

#### 2.1 Capping (Referenz für Balken-Timer)
- **Aufbau:** Ein Kern pro Spielversion (`Core.lua` mainline, `Core_Vanilla.lua`, `Core_Wrath.lua`), dazu ein Modul je Schlachtfeld, ausgewählt über `[AllowLoadGameType …]` in der `.toc` (`Capping.toc:42-66`). Forever ("camelot") lädt den mainline-Zweig, daher `isForever = not isRetail` (`Core.lua:11`). Darkspear Islands nur mit `[AllowLoadGameType camelot]` (`Capping.toc:64`).
- **Eroberungs-Timer:** `AREA_POIS_UPDATED` → `GetAreaPOIInfo`. Je Punktname wird das zuletzt gesehene `textureIndex` gemerkt. Wechselt es auf ein Symbol aus der Tabelle "umkämpft", startet ein Balken mit fester Eroberungszeit (AB `{30, 60}` je nach Solo-RBG, DSI 60 s; `Core.lua:1609-1709`, `Modules/ArathiBasin.lua:43`, `Modules/DarkspearIslands.lua:31`). Pro Balken werden POI-ID und englischer Name gespeichert, damit gechattete Zeiten in gemischten Gruppen gleich lauten. Unbekannte POI-IDs meldet das Addon laut ("TELL THE DEVS", `Core.lua:1601-1607`). Die Atlas-Variante läuft über `atlasName` (`:1666-1700`).
- **Siegprognose:** `UPDATE_UI_WIDGET` auf DoubleStatusBar-Widgets (IDs je BG, für Forever-DSI 7467; `Core.lua:1302-1362`). Die Tick-Zeit wird aus dem Abstand zweier Updates gerundet. Feuert das Widget zweimal kurz hintereinander, sind es die Updates beider Fraktionen. Ein Sprung über 65 Punkte zählt als Flaggen-Eroberung und setzt die Prognose zurück (`:1234-1241`). Für **Forever-AB** gibt es einen eigenen Rechner mit getrennten Ticks je Team; die gehaltenen Basen kommen aus dem DoubleStateIconRow-Widget (iconState 2 = erobert; `:1374-1490`).
- **AV-NPC-Buffs (nur Forever):** Restzeit = 1200 s minus `C_PvP.GetActiveMatchDuration()`, ab `GetActiveMatchState() == Engaged`. Die Stapelzahl ist 4 minus Zahl der zerstörten gegnerischen Türme oder Bunker, gezählt über die POI-IDs "Destroyed" (`Modules/AlteracValley.lua:399-505`).
- **Flaggen-Respawn:** BG-Chat (`L.capturedTheTrigger`) startet einen 12-s-Balken (WSG) bzw. 23 s (DSI) (`Modules/WarsongGulchTwinPeaks.lua:13-18`, `Modules/DarkspearIslands.lua:11-15`). Die WSG-Restzeit kommt aus dem IconAndText-Widget, aber nur in Retail; Forever ist ausgenommen (`:21-40, 65-70`).
- **Warteschlange:** `UPDATE_BATTLEFIELD_STATUS` mit Schätzung/Gewartet bzw. `GetBattlefieldPortExpiration`. Der Pop-Ton läuft auf Master; danach wird `StopSound(id-1)` aufgerufen, um Blizzards eigenen Ton abzuschneiden. Ersatz-Icons, weil Forever für WSG/AB/AV keine Icons liefert (`Modules/QueueTimers.lua:38-125`). Der Start kommt aus `START_TIMER` (`:30-35`).
- **Addon-Comm:** Gesundheit von Bossen/Hauptmännern über einen Unit-Scan (target, focus, mouseover, 40 Nameplates, deren Ziele, raidN-Ziele) mit `UnitHealth/UnitHealthMax`, gesendet per `SendAddonMessage("Capping", "id:hp", "INSTANCE_CHAT")` (`Core.lua:1061-1214`). Die AV-Timer-Synchronisation für Spieler, die spät beitreten, schickt die Restzeit je POI (`Modules/AlteracValley.lua:262-322`). **Im Forever/Retail-Zweig ist das vorhanden, aber auskommentiert** (`SetupHealthCheck` und `CHAT_MSG_ADDON`, `:524-530, 546`; Grund im Code nicht belegt), aktiv nur noch in TBC (`Modules/AlteracValley_TBC.lua:265-271`). ForeverBG verweist bei Chatzeilen im BG auf Cappings Issue #189 "Blizzard restricted this" (`ForeverBG/Bars.lua:68`).
- **Sonstiges:** Gossip-Automatik bei AV-NPCs (`Modules/AlteracValley.lua:150-204`). Setzt beim Login Arena-CVars (`Core.lua:1828-1830`). Klick auf einen Balken schickt ihn in den Chat (`capping:customchat`).
- **Lokalisierung:** 11 Sprachen, Chat-Trigger als Teilstring je Sprache (`Locales/deDE.lua:14`).
- **Forever:** POI/Widget/Match-Dauer funktionieren. Chat-Parsing hängt an Widerspruch 2. Comm ist abgeschaltet.

#### 2.2 BattleGroundEnemies
- **Roster:** Alle 2 s `RequestBattlefieldScoreData()` über einen OnUpdate-Ticker (`Main.lua:1116-1127`), dann `C_PvP.GetScoreInfo(i)` oder als Rückfall `GetBattlefieldScore` (`:2198-2250`), Ereignis `UPDATE_BATTLEFIELD_SCORE` (`:2271`). Weil das Ereignis seit 10.0 nicht mehr regelmäßig feuert, wird es manuell nachgeschoben (`:2432`).
- **Units je Spieler** in fester Rangfolge: Arena (Flaggenträger in BGs) > Nameplate > target > focus > Ziele der Verbündeten (`Main.lua:1477-1483`, `:1612`, `Mainframe.lua:1348`). HP über `UnitHealth` (`PlayerButton.lua:785`).
- **Kampflog** für Zauber, DR, Trinkets, Covenant und GUID-Zuordnung (`Main.lua:1811-1830`).
- **Objekt/Respawn:** Flaggen- bzw. Orb-Debuffs über Auren, beim Tod ein Respawn-Cooldown (`Modules/ObjectiveAndRespawn.lua:138-241`). Target-Calling per Comm existiert, ist aber auskommentiert (`Messaging.lua:149-290`).
- **Forever:** keine 16001-Toc. Kampflog (`HasRestrictions`), Zahlen aus `UnitHealth` (`SecretReturns`) und Rangliste (`SecretInActivePvPMatch`) brechen alle. Das Konzept haben WSGForever und BTF mit Secret-tauglichen Techniken nachgebaut.

#### 2.3 REFlex (nur Retail)
- Bei `PVP_MATCH_COMPLETE` (`REFlex.lua:401`) wird die **ganze Rangliste** gespeichert (`GetBattlefieldScore` für alle, `:913`), dazu `GetBattlefieldTeamInfo` (Rating/MMR, `:922-923`), `GetBattlefieldStatData` je Stat-Spalte aus `C_PvP.GetMatchPVPStatColumns` (`:887, 929`), Gewinner und `GetActiveMatchDuration` (`:889-894`). Versions-Comm in der Gilde (`:397`).
- Für uns relevant nur als Idee "volle Rangliste plus BG-Statistikspalten im Verlauf".

#### 2.4 BG Timers (Forever)
- **Eine Datei** (`BGTimers.lua`, 3620 Zeilen), nur Englisch (Textvergleich gegen englische Namen).
- **Zustand von Zielen:** zuerst Wörter in Name/Beschreibung des POI ("destroyed", "conflict", "alliance" …), dann **gelernte Symbol-Bedeutung**: Wenn eine Chatzeile den echten Zustand verrät, wird gespeichert, welches `textureIndex` dazugehört (`:737-779`). Für ältere Clients gibt es den Rückfall `GetMapLandmarkInfo` (`:713-726`).
- **Chat defensiv:** Ist `arg1` secret, wird es geloggt, eine Kartensynchronisation in 1 s angesetzt und einmalig gewarnt (`:3331-3345`). Hört BG-System-, Monster- und Boss-Emote-Chat (`:3322-3328`).
- AV-Bosse über `UnitHealth` mit Lesbarkeitsprüfung (`:954, 973`), Verlauf (max. 100, `:471-486`), Spielzeit aus `GetBattlefieldInstanceRunTime` (`:1443`), Mini-Ansicht automatisch im Kampf (`:3374-3385`).
- **Bewertung:** solide Rückfallkette (Chat → Karte), aber sprachgebunden. Unser Ansatz mit Client-Namen ist besser.

#### 2.5 Forever BG (Forever)
- **Prinzip:** Chat wird nie gelesen, alles kommt aus Widgets und Karte (`Battlegrounds.lua:1-2`). Werte aus dem Spiel laufen durch `ns.safe` (`issecretvalue`, `Core.lua:48-50`).
- **Generischer Widget-Scan:** `GetTopCenterWidgetSetID` → `GetAllWidgetsBySetID`, für jedes Widget IconAndText und DoubleStatusBar probieren (`Core.lua:165-200`). So braucht es keine festen Widget-IDs. `/fbg dump` speichert die Widgets für Fehlerberichte (`:218`).
- **Win Math** (`WinMath.lua`, reine Funktionen und getestet): AB mit Forever-Ticks (+10 alle 12/9/6/3 s für 1-4 Basen, +30/s bei 5); Ausgabe "Halte N Basen", "Nimm 1 mehr", "Kannst 1 verlieren" (`:7-50`). Tick-Lernen für DSI und andere, Sprung über 65 = Flagge (`:53-85`). WSG "nächste Eroberung gewinnt" (`:87-107`). AV-Buffs um 20:00 (`:109-115`).
- **WSG-Flaggen ohne Chat:** Die zwei "x/3"-Widgets mit `state == 2` bedeuten "trägt die Flagge". Endet das Tragen, ohne dass sich der Punktestand ändert, war es ein Drop, und ein 10-s-Rückkehrbalken startet (`Battlegrounds.lua:147-160`). Eine Flaggen-Positions-Sonde läuft über `GetBattlefieldFlagPosition` (`:121-140`).
- **Rez-Wellen je Friedhof** (`Rez.lua`): Der Zyklus wird beim eigenen Tod aus der Spielangabe gelernt (`AREA_SPIRIT_HEALER_IN_RANGE`, `PLAYER_DEAD`) bzw. beim Eroberen einer Basis geschätzt ("est."). Der Ort ist der nächstgelegene Friedhof-POI zur Spielerposition (`:1-11, 37-56, 130-160`). In WSG gibt es einen gemeinsamen 30-s-Takt ab Toröffnung.
- **Spiele bis Ehrfürchtig** (`Rep.lua`): Ruf pro Spiel und pro Marke wird aus eigenen Partien gemessen, die BG-Woche ergibt sich aus `GetSecondsUntilWeeklyReset`, der Talent-Bonus wird erkannt (`:1-30, 129-170`).
- **Chat-Sperre:** Bei `C_ChatInfo.InChatMessagingLockdown()` wird der Chat nicht angefasst (Taint-Gefahr für die Chatbox), der Text kommt nur lokal (`Bars.lua:60-83`). Captures beim Beitritt mitten im Spiel nur "prime", ohne Zeit (`Timers.lua:104-115`).

#### 2.6 WSGForever (Forever; technisch am weitesten)
- **Flaggenträger über `arena1`/`arena2`:** In Forever-BGs enthalten diese Slots die Träger **beider** Teams. Die Seite ergibt sich aus `UnitIsFriend`/`UnitIsEnemy`/Fraktion/Raidzugehörigkeit; ist eine Seite unlesbar, gilt das Gegenteil des anderen Trägers (`Carriers.lua:35-60`). Die Slots sind die "verlässliche Quelle", weil Flaggenmeldungen secret ankommen können (`:215-240`).
- **Geheime HP anzeigen, ohne sie zu lesen:** `UnitHealth(unit, true)` → `StatusBar:SetValue` bzw. `UnitHealthPercent(unit, true, CurveConstants.ScaleTo100)` → `SetFormattedText` (`Core.lua:241-270`). Hinweis im Code: Ein FontString, der einmal einen geheimen Wert zeigte, liefert danach keine Breite mehr.
- **"EFC low"-Banner per Stufenkurve:** `C_CurveUtil.CreateCurve()` vom Typ Step (unter 50 % → 1, sonst 0). Der Füllwert eines unsichtbaren StatusBars beschneidet das Banner, es erscheint also nur bei niedriger HP, ohne dass das Addon die HP kennt (`Carriers.lua:396-420, 480-495`).
- **Callouts über secure Makro:** Ein `SecureActionButtonTemplate` mit `type = "macro"` und `macrotext = "/i <Text>"`: Der Klick des Spielers sendet wie ein eigenes Makro (`Callouts.lua:111-133`, Tastenbelegungen in `Bindings.xml`). Feste Texte, bis zu 10 eigene je Leiste.
- **Weitere:** Rez-Timer (mehrere Mitspieler werden gleichzeitig lebendig = Welle; die Zahl wartender Gegner kommt aus den Ranglisten-Toden; `RezTimer.lua`, Kopf), "Time Elapsed" ab Toröffnung aus `GetBattlefieldInstanceRunTime` und gespeichert über /reload (`MatchTimer.lua`, Kopf), Flaggen-Symbol am Blizzard-Raidframe (`RaidFlag.lua`), Blizzards Träger-Rahmen versetzen/ausblenden (`BlizzCarriers.lua:21, 148-155`), Gegnerliste "light BGE" mit Klick-Anvisieren und Toten aus der Rangliste (`Enemies.lua`, Kopf), Versions-Comm (`Peers.lua:1-30, 85-94`), Auto-Assist für Raidleiter (`AutoAssist.lua`), Verlauf mit Import aus Nova Instance Tracker (`History.lua`).

#### 2.7 Battleground Targets Forever
- Großes Rahmen-Addon (~50k Zeilen) auf Basis von BlitzFramesTwo; Ukrainisch/Englisch.
- **Roster** aus `C_PvP.GetScoreInfo`. Nur eine vollständige, lesbare Antwort, die den Spieler selbst enthält, darf Einträge entfernen; teilweise oder unlesbare Antworten fügen nur hinzu. Die eigene Fraktion wird aus der eigenen Zeile gelernt (`Map/Map.lua:130-215`). Namen werden zum Matchende secret (`:522-524`).
- Unit-Bindung über Nameplates/Gruppenziele mit Versionszählern gegen veraltete Schreibzugriffe (`Map/Map.lua:40-60`). Flaggen-Uhr aus dem DoubleStateIconRow-Widget 1640 (`Effects/FlagClock.lua:9, 53-55`). Nutzt neue Forever-Helfer `C_DurationUtil`, `C_StringUtil.CreateNumericRuleFormatter` und `C_CurveUtil.EvaluateColorValueFromBoolean`.

#### 2.8 rbgs.io
- Erfasst Matches für eine externe Ranglisten-Plattform: Zustände RECORDING/FINAL_PENDING/COMPLETE, Ereignisse `PVP_MATCH_ACTIVE/COMPLETE`, `UPDATE_BATTLEFIELD_SCORE` (`RBGS.lua:129-133, 172`). Flaggen erobert/zurückgebracht kommen aus `GetBattlefieldStatData(index, 1/2)`; die Zuordnung läuft über den Namen, nicht über die Reihenfolge (`ForeverAdapter.lua:111-112, 175-176`). SavedVariables werden vor dem Speichern validiert (`CaptureStore.lua:53`). Ein separates Sonden-Addon `RBGSCompatibility` testet die APIs live.

---

### 3. Diff-Matrix

ja / teilw. / nein. BT = Battle Time v4.5, Fo = Fojji, Cap = Capping, BGE, BGT = BG Timers, FBG = Forever BG, WSGF = WSGForever, BTF = Battleground Targets Forever. REFlex und rbgs.io erscheinen nur bei Verlauf und Statistik.

| Funktion | BT | Fo | Cap | BGE | BGT | FBG | WSGF | BTF |
|---|---|---|---|---|---|---|---|---|
| Warteschlange/Einlass als Balken | ja | ja | ja | nein | nein | ja | teilw. (nur Einlass) | nein |
| Start-Countdown, Blizzard ausblenden | ja | ja | teilw. (Balken) | nein | nein | ja | nein | nein |
| Geistheiler-Welle (eigene) | ja | ja | nein | nein | nein | ja | ja | nein |
| Rez-Wellen je Friedhof / Gegner-Rez | nein | ? | nein | teilw. (Respawn je Gegner) | nein | ja | ja (Mitspieler + Rangliste) | nein |
| Eroberungs-Timer aus Kartenpunkten | ja | ja | ja | nein | ja | ja | nein | nein |
| Exakter Beginn aus BG-Ansage | ja | ja | nein | nein | ja | nein (bewusst) | nein | nein |
| Gelernte Eroberungszeit/Punkte-Rate | ja | ja | nein (Konstanten) | nein | teilw. (Symbole) | ja (Ticks, Ruf) | nein | nein |
| Siegprognose AB/DSI | ja | ja | ja | nein | ja (AB) | ja | nein | nein |
| "Braucht N Basen zum Drehen" / "Kannst 1 verlieren" | teilw.¹ | ja | nein | nein | nein | ja | nein | nein |
| WSG "nächste Eroberung gewinnt" | nein | ? | nein | nein | nein | ja | nein | nein |
| Flaggenposition auf Karte (BT: `UI/BattlegroundMap.lua:6-13, 141-149`) | ja | ja | nein | nein | nein | teilw. (Sonde) | nein | nein |
| Flaggenträger mit Name/Klasse/HP (BT: nur Flaggensymbol auf der Karte) | nein | ja | nein | ja (Retail) | nein | nein | ja | ja |
| "Gegner-Träger niedrig"-Alarm | nein | ? | nein | nein | nein | nein | ja (Kurve) | nein |
| Flaggen-Drop/Rückkehr-Timer | nein | ja | nein | nein | ja | ja (ohne Chat) | ja | teilw. (Uhr) |
| Flaggen-Respawn nach Eroberung | nein | teilw. | ja | nein | ja | ja | ja | nein |
| AV-Generäle HP | ja | ja | nein (deaktiviert) | nein | ja | nein | nein | nein |
| AV-NPC-Buffs um 20:00 | nein | ? | ja | nein | nein | ja | nein | nein |
| Alarm bei Angriff auf eigenes Ziel | ja | ? | nein | nein | teilw. (Warnfarben bei ablaufenden Timern) | nein (Raidwarnung erst, wenn das Spiel kippt) | nein | nein |
| Gegnerliste mit HP, Klick-Anvisieren | nein | ja | nein | ja | nein | nein | ja | ja |
| Eigene BG-Karte (HUD) | ja | ja | nein | nein | nein | nein | teilw. (Punkte größer) | nein |
| Shift+Tab-Rangliste | ja | nein | nein | nein | nein | nein | teilw. (Zeit-Tab) | nein |
| Zeit im Chat teilen | ja (+Kopierfeld) | nein | ja (Klick) | nein | nein | ja (Shift/Ctrl) | ja (secure Makro) | nein |
| Callout-Leiste (feste Rufe) | nein | nein | nein | nein | nein | nein | ja | nein |
| Addon-Comm im BG | nein | nein | auskommentiert | auskommentiert | nein | nein | ja (Version) | nein |
| Gilden-/Freunde-Warteschlange | ja | ja | nein | nein | nein | nein | nein | nein |
| Verlauf eigene Werte | ja | ja | nein | nein | ja | nein | ja | nein |
| Verlauf ganze Rangliste / BG-Statistik (Caps/Returns) | nein | nein | nein | nein | nein | nein | ja (Hover) | nein |
| Marken/Ruf je Partie | ja | teilw. | nein | nein | nein | ja (+Spiele bis Ehrfürchtig) | nein | nein |
| Einstellungen je BG | ja | ja | nein | ja (Profile je Größe) | ja | teilw. | nein | ja |
| Lokalisiert | 4 | 8 | 11 | viele | nur en | nur en | nur en | uk/en |
| Clients | Retail/Era/TBC/Forever | Forever | alle | Retail/Classic | Forever | Forever | Forever | Forever |

¹ Unsere Prognose rechnet schon `need` = Basen, die der Unterlegene zum Drehen halten müsste (`BattleTime/Assist/BattlegroundForecast.lua:4, 38-39, 70`). Es fehlt die Sicht des Führenden ("kannst 1 Basis verlieren und gewinnst trotzdem") und die Aufforderung "nimm 1 mehr".
REFlex: volle Rangliste, Rating und Stat-Spalten im Verlauf (Retail). rbgs.io: Caps/Returns je Spieler bei Matchende (Forever).

---

### 4. Empfehlungen

#### Übernehmen (Technik → Spielerwert)

| # | Was | Technik (Quelle) | Spielerwert | Forever | Bezug Fojji-Lückenliste |
|---|---|---|---|---|---|
| 1 | **Flaggenträger in WSG/DSI** mit Name, Klasse, HP-Balken | `arena1/2` als Träger-Slots beider Teams, Seite über `UnitIsFriend` mit Gegenteil-Regel; HP ungelesen an StatusBar/`UnitHealthPercent`+Kurve (WSGForever `Carriers.lua:35-60`, `Core.lua:241-270`). Unser `BattlegroundBosses.lua` nutzt schon Kurve und Durchreichen | hoch (WSG-Kernfunktion) | ja | schon Lücke P1, neue Technik |
| 2 | **"Gegner-Träger unter 50 %"-Alarm** | Stufenkurve, Füllwert schneidet das Banner (WSGForever `Carriers.lua:396-495`) | hoch, billig nach #1 | ja | neu |
| 3 | **Flaggen-Drop/Rückkehr ohne Chat** | "x/3"-Widgets `state == 2` = trägt; Tragen endet ohne Punktänderung = Drop → 10-s-Balken (ForeverBG `Battlegrounds.lua:147-160`); Respawn nach Eroberung über einen Punktsprung | mittel-hoch | ja (Widgets nicht secret) | schon Lücke P1, robuste Quelle |
| 4 | **AV-NPC-Buff-Balken (20:00)** mit Stapelzahl | `1200 − GetActiveMatchDuration()` ab Engaged; Stapel = 4 − zerstörte gegnerische Türme/Bunker aus POI-IDs (Capping `AlteracValley.lua:399-505`, ForeverBG `WinMath.lua:109-115`) | mittel (AV-Taktik) | ja | neu |
| 5 | **"Kannst 1 verlieren" / "nimm 1 mehr"** (Sicht des Führenden) und WSG "nächste Eroberung gewinnt" | reine Funktionen auf unserer BaseState (ForeverBG `WinMath.lua:7-107`) | hoch, billig (Erweiterung von `need`) | ja | Ergänzung zu LT-619 |
| 6 | **Generischer TopCenter-Widget-Scan** statt fester IDs | `GetTopCenterWidgetSetID` + `GetAllWidgetsBySetID` (ForeverBG `Core.lua:165-200`), dazu Dump-Befehl für Berichte | Robustheit bei neuen BGs/IDs | ja | neu (Technik) |
| 7 | **Restriktionszustand protokollieren** | `C_RestrictedActions.GetAddOnRestrictionState` für Combat, PvPMatch und Chat in `DebugProbes.lua:388` ergänzen; erklärt, wann Rangliste und Chat secret sind | löst Widerspruch 1 | ja | neu (Check) |
| 8 | **Rez-Wellen der Gegner/je Friedhof** | ForeverBG: Zyklus beim eigenen Tod lernen, beim Eroberen schätzen, Ort = nächster Friedhof-POI (`Rez.lua`); WSGForever: Mitspieler werden gleichzeitig lebendig + Ranglisten-Tode (`RezTimer.lua`) | mittel (Timing von Angriffen) | ja | neu |
| 9 | **Callout-Leiste über secure Makro** (feste Texte: "Inc Hof", "EFC Mitte") | `SecureActionButtonTemplate`, `type=macro`, `macrotext="/i …"` (WSGForever `Callouts.lua:111-133`); `macrotext` ist in Forever vorhanden (`SecureTemplates.lua:459`) | hoch in WSG/AB; umgeht womöglich das Kopierfeld | **im Spiel prüfen**, ob das Makro unter `InChatMessagingLockdown` sendet | neu |
| 10 | **Spiele bis Ehrfürchtig** | Ruf je Sieg/Niederlage und je Marke aus eigenen Partien messen, BG-Woche über Weekly-Reset (ForeverBG `Rep.lua`). Unser Verlauf hat Ruf und Marken je Partie schon | mittel (Langzeitziel) | ja | neu, passt zu Level-Time-Statistik |
| 11 | **Caps/Returns im Verlauf** | `GetBattlefieldStatData(index, col)` mit `GetMatchPVPStatColumns`, Zuordnung über den Namen (rbgs.io `ForeverAdapter.lua:111-176`, REFlex `:887-929`); nur bei Matchende lesen | mittel | offen: BTF meldet, dass Namen zum Matchende secret werden; rbgs.io liest genau dann. Zeitpunkt (bei `PVP_MATCH_COMPLETE` oder davor) per Check klären | neu |
| 12 | Kleinigkeiten | Pop-Ton auf Master und Blizzards Ton per `StopSound(id-1)` abschneiden (Capping `QueueTimers.lua:85-90`); "Time Elapsed" ab Toröffnung über /reload gespeichert (WSGForever `MatchTimer.lua`); unbekannte POI-IDs als DebugLog-Check melden (Capping `Core.lua:1601`); Mini-Ansicht im Kampf (BGT `:3374`) | klein | ja | neu |

Grenze bei #9: `SetAttribute` ist im Kampf gesperrt. Das passt also nur für feste Texte, nicht für unsere dynamischen Eroberungszeiten (dafür bleiben Teilen und Kopierfeld).

#### Nicht übernehmen

| Was | Warum |
|---|---|
| Kampflog-Auswertung (BGE: DR, Trinkets, Zauber) | `COMBAT_LOG_EVENT_UNFILTERED` hat in Forever `HasRestrictions`; ForeverBG: "client forbids addons from listening to it" (`Rez.lua:10`). |
| HP rechnen oder per Comm verteilen (Capping-Healthcheck, BGE `UnitHealth` als Zahl) | `UnitHealth` `SecretReturns`; `SendAddonMessage` verbietet geheime Argumente und Addon-Chat ist im BG eingeschränkt (Capping hat es auskommentiert, Grund nicht belegt). Nur ungelesen anzeigen (#1). |
| Addon-Comm im Schlachtfeld (AV-Timer-Sync, Target-Calling) | Chat-Restriktion im PvP-Match (`AddOnRestrictionType.Chat`, `InChatMessagingLockdown`); bei Capping und BGE abgeschaltet. Gilden-Queue außerhalb des BGs bleibt. |
| Herold-Yells / Boss-Emotes als Quelle | `CHAT_MSG_MONSTER_YELL` und `RAID_BOSS_EMOTE` sind `SecretInChatMessagingLockdown`; den AV-Herold in `BattlegroundAnnounce.lua` als "wahrscheinlich tot im Match" behandeln. |
| Englische Textvergleiche (BG Timers) | sprachgebunden; unsere Client-Namen-Methode ist besser. |
| Gossip-Automatik, CVar-Setzen beim Login (Capping) | fremd zum Zweck von Battle Time, ändert Spielerzustand ungefragt. |
| Volles Gegner-Frame-Addon (BTF/BGE-Umfang) | sehr groß (50k Zeilen), eigene Kategorie; höchstens die "light"-Liste wie WSGForever, wenn #1 steht (Fojji-Lücke P3). |
| Feste Eroberungszeiten (Capping) | wir lernen bereits (LT-621); Konstanten nur als Startwert. |

#### Offene Prüfungen (DebugLog-Checks)
- Restriktionszustand Combat/PvPMatch/Chat über die Partie (#7) → klärt Widerspruch 1 (Rangliste).
- `CHAT_MSG_BG_SYSTEM_*` lesbar oder manchmal secret → Widerspruch 2, bestehender Check `LT618.bg.announce`.
- `arena1/2` in Forever-WSG/DSI: beide Träger, Seite lesbar? (Grundlage für #1)
- Secure-Makro `/i` sendet unter `InChatMessagingLockdown`? (#9)

---

## Warum sehen die Einstellungen anderer Addons besser aus? Visueller Vergleich

Stand: 2026-12-09, Branch v4.5. Baut auf `docs/research/fojji-core.md` §8 auf. §8 behandelt die Funktionen, dieses Dokument das Aussehen.

**Quellenlage.**
- Unser echtes Fenster ist nur als v3.0-Screenshot im Repo vorhanden: `curseforge/screenshots/v3.0/UIandUXOverhaul.png` und `curseforge/screenshots/v3.0/DungeonLootSettings.png`. Ich habe jede Aussage zum Screenshot im aktuellen Code geprüft. Die Werte für uns stammen aus dem Code, nicht aus Pixeln im Bild.
- Fojjis Einstellungsfenster: Der Abschnitt ist aus dem Code rekonstruiert (`D:\Games\World of Warcraft\_forever_\Interface\AddOns\FojjiCore\`, Version 4.x) und gegen die CurseForge-Galerie abgeglichen ([Galerie](https://www.curseforge.com/wow/addons/fojjicore/screenshots), Projekt-Slug `fojjicore`, nicht `fojji-core`). Die Bilder liegen direkt auf dem CDN. Sie zeigen **Version 3.0.0**, also den Stand vor dem Umbau der Einstellungen in 4.0.0 (laut Changelog „Kategorien an der Seite und Suchfeld“). Zwei der acht Bilder zeigen Einstellungsseiten: [Appearance](https://media.forgecdn.net/attachments/2006/670/untitled-jpg.jpg) und [Journal Settings](https://media.forgecdn.net/attachments/2006/680/image5-png.png). Weitere zeigen dasselbe Fenster mit anderen Seiten: [Dungeon Journal Map](https://media.forgecdn.net/attachments/2006/677/image2-png.png), [Routes](https://media.forgecdn.net/attachments/2006/678/image3-png.png), [World Routes](https://media.forgecdn.net/attachments/2006/679/image4-png.png), [Wishlist-Ausschnitt](https://media.forgecdn.net/attachments/2006/681/image6-png.png) und [Weltkarten-Dock](https://media.forgecdn.net/attachments/2006/673/image-png.png). Als Stilprobe dient zusätzlich das Fojji-BG-Fenster des Nutzers (`fojjiMinimap.png`).
- Die Bilder der anderen Addons haben unbekannte Auflösung und UI-Skalierung. Deshalb vergleiche ich keine Pixelgrößen zwischen Addons, sondern nur Verhältnisse und Bauweisen.
- Details! habe ich nicht gefunden. Questie und Capping zeigen auf wowcalc keine Einstellungsfenster.

---

### 1. Kurzfazit: Warum die anderen besser aussehen

1. **Sie haben eine klare Schrift-Hierarchie, wir nicht.** Bei uns ist alles 12 pt Friz:
   - Abschnittskopf: `GameFontNormal`, also 12 pt und gold (Forever `Fonts.xml`: `SystemFont_Shadow_Med1` height 12)
   - Regler-Beschriftung: ebenfalls `GameFontNormal`
   - Haken-Beschriftung: `GameFontHighlight`, 12 pt und weiß
   - Reiter: 12 pt

   Im Screenshot sieht der Regler „Size“ deshalb genauso aus wie der Abschnittskopf „Preset“. Die anderen setzen ihre Köpfe deutlich größer:
   - Fojji: 19 / 14 / 13 / 11,5 / 10
   - Blizzard: Abschnittskopf `GameFontHighlightLarge` (16) in einer 45 px hohen Zeile
   - WeakAuras: ca. 1,4-fache Kopfgröße mit Pfeil
2. **Sie nutzen eine einzige Formensprache, wir zwei gemischte.** Bei uns stehen Blizzard-Texturen neben eigenen flachen Elementen mit 1-px-Rand:
   - Blizzard: Haken (`UICheckButtonTemplate` 26 px mit gelbem Haken), Regler (`UI-SliderBar-*`), Eingabe (`InputBoxTemplate`), rotes Schließen-X (`UIPanelCloseButton`), Tooltip-Rahmen 14 px
   - flach: Knöpfe, Reiter und Seitenleiste in Navy `buttonFace {0.11,0.12,0.2}` mit braungoldenem Rand `{0.5,0.38,0.14}`

   ElvUI ist komplett flach. BigWigs und DBM sind komplett Blizzard. Fojji ist komplett flach oder, im Look „WoW Classic“, komplett Blizzard (`Skin.lua`).
3. **Unser echtes Fenster verletzt unsere eigene DESIGN.md, der Klickdummy kaum.** Der Klickdummy ist schon nah an den guten Addons. Der Code weicht davon ab:

   | | DESIGN.md / Klickdummy | echtes Fenster |
   |---|---|---|
   | Zeilenhöhe | 32 | 26 |
   | Knopfhöhe | 28/32 | 22 |
   | Abstand Haken zu Text | 8–10 | 2 |
   | Abstand zwischen Gruppen | 16 | 8 (`SECTION_GAP`) |
   | weitere Abstände | Raster 4/8/12/16/24 | 6 und 10 außerhalb des Rasters |
   | Farben | neutrale Tokens `#08080a`, `#555`, `#1d1d1d` | Standard-Preset `classic` in Navy mit Goldbraun |
4. **Sie haben Flächen und Gruppen, wir nur eine Fläche.**
   - Bei uns sind Abschnitte nur eine 1-px-Linie mit 60 % Deckkraft (`CreateSectionHeader`).
   - ElvUI, DBM und BigWigs legen umrandete Gruppenkästen an.
   - Fojji staffelt fünf fast schwarze Töne: frame 0,018, header 0,022, sidebar 0,025, content 0,035, field 0,024. Dazu kommen 40 px hohe Kopfbalken je Abschnitt.
   - Blizzard legt den Inhalt in einen Innenrahmen (`Options_InnerFrame`).
5. **Bei uns wird alles in die volle Breite gezogen.** Regler, „Vorschau“-Knopf und die 2 × 2 Fußknöpfe laufen über die ganze Inhaltsbreite (Screenshot: der Regler ist rund 870 px breit). Andere begrenzen die Breite:
   - Blizzard: Regler fest 250 px, Knöpfe 200 px
   - ElvUI und Plater: feste Zellen von ca. 170 px
   - Fojji: Raster mit Spalten
6. **Bei uns gibt es keine Spalte, an der die Steuerelemente ausgerichtet sind.** Auf derselben Seite stehen drei Ausrichtungen:
   - Haken mit Text rechts
   - Regler mit Text darüber
   - Auswahlliste mit Text links daneben („Visibility [Always]“)

   Blizzard setzt alle Steuerelemente an eine Linie (`CENTER-80`), die Texte stehen links (`indent+37` bis `CENTER-85`). Bei Fojji steht in jeder Zeile der Text links und das Element rechts.
7. **Unsere Symbole sind bunt und unruhig.** Jeder Reiter und jede Zeile der Seitenleiste trägt ein vollfarbiges Zaubersymbol, im Screenshot 19 Stück. Die anderen bleiben ruhiger:
   - Fojji: einfarbige Glyphen in drei Helligkeiten (`TONE_ALPHA {1, 0.64, 0.42}`)
   - BigWigs: kleine einfarbige Glyphen
   - Leatrix und DBM: gar keine Symbole
8. **Unser Fenster ist leer und durchscheinend.**
   - Die Höhe richtet sich nach der längsten Seite, kurze Seiten bleiben deshalb zu rund 60 % leer.
   - Die Deckkraft ist 0,95 (`UI/Options/Core.lua:12`, `BattleTime/UI/Options.lua:14`). Im Screenshot scheinen Namensplaketten durch.
   - Fojji, Blizzard und ElvUI sind deckend. Fojji hellt dazu die Ecken leicht auf (Theme `glow` mit 0,06–0,12 Deckkraft).

**Funktional ist §8.3 weitgehend erledigt.**

| Punkt | Inhalt | Stand | Beleg |
|---|---|---|---|
| 1 | Zurücksetzen je Einstellung | erledigt | `CHANGED.*` |
| 2 | Suche | erledigt | 30 Treffer, unscharf, letzte 5 (`SEARCH.*`) |
| 3 | Größe ziehbar, Position und Reiter gemerkt | erledigt | `CreateSizeGrip`, `savePosition`, `state.tab/sub` |
| 4 | Sperren erklärt | erledigt | `OPTIONS_REQUIRES` |
| 5 | „n an“ und Vorschau als Umschalter | erledigt | `SectionCount`, `OPTIONS_PREVIEW_STOP` |
| 6 | Seite „Addons“ | **offen** | kein `EnableAddOn` |
| 7 | Kopierfeld und Import | **teilweise** | Text wird markiert (`Export.lua:103`); „Kopiert!“ und die Namensabfrage fehlen |

Der Rückstand liegt also fast nur noch im Aussehen.

---

### 2. Die anderen Addons im Einzelnen

#### 2.1 Fojji Core (aus dem Code, abgeglichen mit Screenshots von v3.0.0)
Quellen: Code `FojjiCore/UIKit.lua`, `UIKitPieces.lua`, `Options.lua`, `Skin.lua`, die Stilprobe `fojjiMinimap.png` (lokal, untracked) und die CurseForge-Screenshots [Appearance](https://media.forgecdn.net/attachments/2006/670/untitled-jpg.jpg) und [Journal Settings](https://media.forgecdn.net/attachments/2006/680/image5-png.png) (beide v3.0.0, Theme „Sunset“, Fenster ca. 1340 × 975 Bildpunkte).

**Aufbau.**
- Feste Seitenleiste links mit Gruppen in Großbuchstaben, Kopf 68 px (`HEAD_H`).
- Unterseiten als Reiter mit Unterstreichung: `TABS = { h = 30, pad = 12 }`, Animation 0,16 s.
- Inhalt im Raster `W.Grid`:
  - Zeilen 38 px, Abstand 4 (im Blizzard-Look 30/2)
  - Abschnittskopf als 40 px hoher Balken mit Grund `panel`
  - Pfeil 14, Titel 13 in Weiß, Zähler 11 rechtsbündig in `dim`

**Schrift.**
- Eigene serifenlose Schrift `Numen.ttf` (`UIKit.lua:5`).
- Alle Größen ×0,93 (`K.SCALE`) und **auf ganze Bildschirmpixel gerundet** (`setFont`, `pixelsPerUnit`), Schatten 1 px.
- Fünf Stufen (`UIKitPieces.lua:110`):

  | Stufe | Größe | Farbe |
  |---|---|---|
  | title | 19 | TEXT |
  | heading | 14 | TEXT |
  | body | 13 | TEXT |
  | sub | 11,5 | MUTED |
  | cap | 10 | FAINT, Großbuchstaben |

**Farben** (`Options.lua:32`).
- Kühles Blaugrau statt reinem Schwarz: text 0,88, dim 0,50, border `{0.16,0.18,0.22}`.
- Genau ein Akzent je Theme, Standard „sunset“ `{1, 0.56, 0.22}`. Der Look „WoW Classic“ nutzt Gold `{1, 0.82, 0}`.

**Steuerelemente.** Alle flach, Linien mit 1 Bildschirmpixel (`K.PixelLine` über `PixelUtil`):
- Schalter 30 × 16, Knopf 10 px, gleitet in 0,12 s; der Rand wird bei „an“ zum Akzent.
- Regler 46 hoch: Text 13 links, Wert 12 rechts, Spur 6 px mit Akzentfüllung (0,85), Daumen 10 × 16, Mausrad.
- Knopf 26 hoch, Text 13. Varianten ghost, primary (Akzent 0,26 Grund) und danger.
- Die ganze Zeile ist klickbar: Hover macht den Text weiß, Rechtsklick setzt zurück.

**Gut.** Strenge Typo-Leiter, einfarbige Ruhe mit einem Akzent, Tonstufen statt Rahmen, pixelgenaue Linien, ganze Zeilen als Ziel.

**Was die Screenshots zeigen (v3.0.0) im Vergleich zur Rekonstruktion.**

| Aspekt | Rekonstruktion aus dem Code (4.x) | Screenshot (3.0.0) |
|---|---|---|
| Seitenleiste | fest links, Gruppen in Großbuchstaben, Kopf 68 | bestätigt: Logo mit Version oben (ca. 85 px hoch), Gruppen „RAID TOOLS“, „FOREVER TOOLS“, „FOJJI WEAKAURAS“, „SETTINGS“ klein, in Großbuchstaben und im **Akzent Orange**, darunter eine 1-px-Linie je Gruppe. Einfarbige weiße Glyphen. Aktiver Eintrag: orange Marke links und warm getönter Grund |
| Kopf | Titel 19 | bestätigt: Titel groß und weiß, daneben auf derselben Zeile ein Untertitel in Grau („Theme, font, window and minimap“), darunter ein Trenner mit orangem Verlauf. Schließen: flaches Quadrat mit rotem X und Rand |
| Abschnitte | Kopfbalken 40 hoch mit Grund `panel`, Pfeil, Zähler | **anders je Seite:** „Appearance“ hat Karten (Fläche etwas heller als der Grund, ohne sichtbaren Rand) mit einer kurzen orangen Marke links am weißen Kopf, darunter ein grauer Erklärsatz. „Journal Settings“ hat nur orange Kopftexte mit durchgehender 1-px-Linie, ohne Fläche. Pfeil und Zähler sind in 3.0.0 nicht zu sehen (kamen erst mit dem Umbau in 4.0.0) |
| Raster | `W.Grid`, Zeilen 38 | zwei Spalten auf beiden Seiten. Jede Einstellung hat eine graue Erklärzeile darunter (zwei Zeilen, umgebrochen), dadurch wirken die Zeilen ca. 60–65 px hoch |
| Schalter und Haken | Schalter 30 × 16 | „Appearance“: orange Pillen-Schalter, wie im Code. „Journal Settings“: **eckige Kästchen** ca. 16 px, an = orange gefüllt, aus = schwarz mit grauem Rand. Fojji mischte in 3.0.0 also selbst zwei Formen |
| Auswahl und Knöpfe | Knopf 26, ghost/primary/danger | Auswahllisten flach, dunkel, volle Kartenbreite mit Pfeil rechts. Knöpfe flach dunkelgrau mit hellem 1-px-Rand und weißer Schrift. „Export“/„Import“ haben eine feste Breite (ca. 210), „Reset“ die Breite des Texts. Kein farbiger Primärknopf zu sehen |
| Farben | kühles Blaugrau, ein Akzent | Mit Theme „Sunset“ und Hintergrundbild wirkt das Fenster **warm braun**, nicht blaugrau. Das Fojji-Logo liegt als großes Wasserzeichen im Inhalt, die Ecken leuchten orange. Akzent nur Orange; Texte weiß, Erklärungen grau |
| Fuß | – (nicht rekonstruiert) | eigene Zone mit dunklerem Ton und Trenner: links „Type /fc to open this window“, rechts Symbole (Twitch, Discord, …) und zwei gleich breite Knöpfe „Reload UI“ und „Close“ (ca. 125 px) |
| Leerraum | – | Auch Fojji lässt kurze Seiten leer: „Appearance“ und „Journal Settings“ sind unten zu ca. 50–60 % leer. Das Hintergrundbild füllt die Fläche, deshalb fällt es weniger auf als bei uns |

Folgerungen für uns:
- Die Navigation (Seiten in der Seitenleiste, Gruppen in Großbuchstaben) ist durch den Screenshot belegt. Das stützt P3 #10.
- Ein Untertitel neben dem Seitentitel und eine graue Erklärzeile unter jeder Einstellung sind die auffälligsten Mittel, die wir nicht haben. Wir zeigen Erklärungen nur als Tooltip.
- Den Leerraum löst Fojji nicht durch Layout, sondern durch das Hintergrundbild (P3 #13, „Theme-Hintergründe“).
- Fojjis eigene 3.0.0 mischt Pillen-Schalter und Kästchen. Das macht unseren Stilbruch (Punkt 2 im Kurzfazit) nicht besser, zeigt aber, dass die Wirkung vor allem von Farbe, Schrift und Flächen kommt.

#### 2.2 ElvUI
Screenshot: [ElvUI General](https://wow.zamimg.com/uploads/screenshots/normal/1182190.png) (Quelle: [Wowhead ElvUI-Guide](https://www.wowhead.com/guide/elvui-addon-setup-customization)). Lokal: `settings-shots/elvui-1182190.png`.

**Aufbau.**
- Seitenleiste mit Logo und vollbreiten Knöpfen, der aktive hat einen Goldrand.
- Oben eine Aktionsleiste (Install, Status, Movers, Suche) und eine Reiterreihe für Unterseiten.
- Inhalt in umrandeten „Inline-Gruppen“ (Textures, Colors, Monitor, UI Scale ...) mit dem Gruppentitel über dem Kasten.

**Gut.**
- Alles flach, schwarz-grau mit einem Gold für Titel und Beschriftungen.
- Steuerelemente in einem festen Zellenraster, die Beschriftung steht über dem Element.
- Regler sind kurz und haben Min- und Max-Zahlen sowie ein Wertfeld.
- Gruppenkästen machen die Seite in einem Blick erfassbar. Sehr dicht, trotzdem aufgeräumt.

#### 2.3 Plater
Screenshot: [Plater Options](https://puu.sh/CawdR/4ab67d8fbb.png) (Quelle: [Wowhead Plater-Guide](https://www.wowhead.com/guide/plater-nameplates-addon)). Lokal: `settings-shots/plater.png`.

**Aufbau.**
- Großer Titel mit Untertitel links oben, rechts zwei Reiterreihen als Knopfraster.
- Inhalt in drei Spalten mit orangen Gruppenköpfen. Jede Zeile hat die Form „Label: [Element]“.

**Gut.** Eindeutiger Seitentitel. Spalten mit fester Breite, kurze Elemente.

**Schwach.** Sehr kleine Schrift und sehr dicht. Kein Vorbild für die Dichte, aber für die festen Breiten.

#### 2.4 WeakAuras
Screenshot: [WeakAuras Optionen](https://wowcalc.net/addons/screenshots/weakauras-1.webp) (Quelle: wowcalc.net-Addon-Wiki, Bilder laut Seite von den Projektseiten der Autoren). Lokal: `settings-shots/wc-weakauras-1.webp`.

**Aufbau.**
- Blizzard-Rahmen mit rundem Logo.
- Links eine Liste mit Suche, rechts zwei Reiterreihen und darunter einklappbare Abschnitte („Text Settings“, „Position Settings“) mit Pfeil und großem weißen Titel.
- Kleine goldene Beschriftungen über den Elementen. Kopf- und Fußleiste haben Aktionen mit Symbol und Text.

**Gut.**
- Klare Stufen: Abschnittskopf ca. 1,4 × Text, Beschriftung klein und gold, Wert weiß.
- Regler als Balken mit Pfeilen links und rechts und der Zahl in der Mitte.
- Trennlinien zwischen den Abschnitten.

#### 2.5 BigWigs
Screenshot: [BigWigs Optionen](https://wowcalc.net/addons/screenshots/bigwigs-1.webp). Lokal: `settings-shots/wc-bigwigs-1.webp`.

**Aufbau.**
- Blizzard-Dialograhmen mit Reitern oben.
- Linker Baum mit kleinen einfarbigen Glyphen, rechts der Inhalt in einem Innenrahmen. Fuß mit Statuszeile und Schließen.

**Gut.** Durchgehend Blizzard-Look, deshalb wirkt es stimmig. Die einfarbigen Glyphen in der Liste wirken ruhig.

#### 2.6 Deadly Boss Mods (alte Version 7.2.4)
Screenshot: [DBM Optionen](https://wowcalc.net/addons/screenshots/dbm-2.webp). Lokal: `settings-shots/wc-dbm-2.webp`.

**Aufbau.** Baum links, rechts umrandete Gruppenkästen („Voice Selections“, „Voice Pack Options“), darin ein Raster mit zwei Spalten. Die Beschriftung steht gold über der Auswahlliste.

**Gut.** Gruppenkästen und Zellen mit gleicher Breite.

#### 2.7 Leatrix Plus (alte Version 7.2.14)
Screenshot: [Leatrix Plus](https://wowcalc.net/addons/screenshots/leatrix-plus-1.webp). Lokal: `settings-shots/wc-leatrix-plus-1.webp`.

**Aufbau.**
- Seitenleiste ohne Symbole mit Lücken zwischen den Gruppen, die aktive Seite ist ein Goldbalken.
- Großer Seitentitel und viel Ruhe. Der Fuß hat nur „Reload“.

**Gut.** Minimalismus: eine Schrift, zwei Farben, Gruppierung durch Abstand.

#### 2.8 Blizzard-Einstellungen (Retail 10.0+, aus dem Quelltext)
Quelle: `.cache/wow-ui-source/live/Interface/AddOns/Blizzard_Settings_Shared/` (kein Screenshot heruntergeladen).

**Aufbau.**
- Fenster 920 × 724 (`Blizzard_SettingsPanel.xml:5`).
- Kategorienliste 199 breit, Inhalt 16 rechts davon.
- Abschnittskopf `SettingsListSectionHeaderTemplate`: 45 hoch, `GameFontHighlightLarge` (16 pt).
- Einstellungszeile `SettingsListElementTemplate`:
  - Text `GameFontNormal`, links ab `indent+37` bis `CENTER-85`
  - Element ab `CENTER-80` (`Blizzard_SettingControls.lua:334/576`)
  - Regler mit Pfeilen fest 250 (`:656`), Knopf 200 × 26 (`:834`)
  - Hover-Grund über die ganze Zeile (`HoverBackgroundTemplate`)

**Gut.** Eine Ausrichtungsspalte für alle Elemente, feste Elementbreiten, Hover je Zeile, deutlich größerer Kopf.

---

### 3. Vergleich: andere ↔ unser Klickdummy ↔ unser echtes Fenster

„Andere“ ist die beste Praxis aus Abschnitt 2. „Dummy“ ist `docs/clickdummy/project/Options.dc.html`; `BattleTime.dc.html` nutzt dieselben Werte: 13 px, Abstände 8/24, Zeilen 32. „Echt“ ist der Code (Datei:Zeile).

| Aspekt | Andere | Klickdummy | Echtes Fenster | Bewertung |
|---|---|---|---|---|
| Navigation | Seitenleiste für Seiten, Reiter für Unterseiten (Fojji, im Screenshot bestätigt; ElvUI, Blizzard, Leatrix) | **Seitenleiste 210 mit den 9 Seiten**, Unterseiten als Textreiter darüber | **umgekehrt:** 9 Reiter oben (`TabStrip`, `TABS_TOP -42`), Unterseiten in einer Seitenleiste je Reiter (`SIDEBAR_ROW 28`) | Dummy = Branchenstandard, Code weicht ab |
| Kopf | Titel groß, Aktionen rechts, Trenner | Titel 18/700 gold, Suche 240 × 32, Schließen 32 mit Rand, Trenner `#333` | Titel `GameFontNormal` 12, Suche 150 (`SEARCH.WIDTH`) mit `InputBoxTemplate`, rotes Blizzard-X 24 | Kopf ohne Gewicht |
| Schrift-Hierarchie | 4–5 Stufen (Fojji 19/14/13/11,5/10; Blizzard 16 für Köpfe) | Abschnitt 14/600 gold, Haken 14, Regler 13, Notiz 12 | alles 12 Friz (`GameFontNormal`/`GameFontHighlight`); Abschnitt und Reglertext gleich | **größter Unterschied** |
| Farben | neutrales Dunkel plus **ein** Akzent | Tokens `rgba(8,8,10,.95)`, `#555`, `#1d1d1d`, Gold | Preset `classic`: Navy `{0.04,0.05,0.1}`, Goldbraun-Rand, Navy-Knöpfe (`Theme.lua:34-62`) | Code ≠ DESIGN.md |
| Flächen und Gruppen | Kästen (ElvUI, DBM), Tonstufen und Kopfbalken (Fojji) | eine Fläche, Abschnittskopf mit Unterstrich `#2c2c2c` | eine Fläche, Kopf 18 hoch und Linie mit 60 % (`Widgets.lua:84, 561`) | bei beiden schwach |
| Ausrichtung | eine Elementspalte (Blizzard `CENTER-80`) oder Text über dem Element im Raster (ElvUI) | Haken mit Text rechts; Auswahl und Eingabe mit Text links und Element rechts; Regler mit Text darüber | Haken mit Text rechts (Abstand 2); Regler mit Text darüber (44 hoch); Auswahl mit Text links und Element direkt dahinter | drei Systeme |
| Elementbreiten | fest: Regler 250 (Blizzard), Zellen ca. 170 (ElvUI) | Regler 100 % einer von 2 Spalten, Auswahl min. 140 | Regler und „Vorschau“ über die volle Breite, Fuß 2 × 2 volle Breite | ausufernd |
| Zeilenrhythmus | 26–38 je nach Dichte, konstant | Haken 34, Auswahl 36, Regler 44, Abstand 4 | `ROW_CHECKBOX 26`, `ROW_CHOOSER 26`, `ROW_SLIDER 44`, `ROW_BUTTON 30`, `SECTION_GAP 8` | ungleich und eng |
| Haken und Schalter | flach (Fojji 30 × 16, ElvUI-Kästchen) oder Blizzard durchgehend | 18 × 18, Gold (`accent-color`) | Blizzard-Haken 26 (`CHECKBOX_SIZE`) | Stilbruch zu den flachen Knöpfen |
| Regler | flache Spur 6 mit Füllung (Fojji); Pfeile und Wert (WA, Blizzard) | Browser-Range in Gold | Blizzard-Spur `UI-SliderBar` 17 hoch, Wert rechts oben | Stilbruch |
| Knöpfe | Höhe 26–28, Breite aus dem Text, ein Primärknopf | 32, Rand `#555`, Primärknopf mit Goldrand | 22 (`BUTTON_HEIGHT`), Navy mit Goldbraun-Rand, oft volle Breite | zu flach, zu breit |
| Symbole | einfarbig oder keine | Platzhalter 16 mit Rand | vollfarbige Zaubersymbole an jedem Reiter und jeder Zeile | unruhig |
| Erklärungen | Tooltip an der ganzen Zeile, teils grauer Untertitel (Fojji-Screenshot: graue Erklärzeile unter **jeder** Einstellung und Untertitel neben dem Seitentitel) | Tooltip, „?“ am Abschnitt, Notiz im Fuß | Tooltip und „?“ (`HELP_SIZE 16`) | gleichwertig |
| Leerraum | Fensterhöhe passend oder Raster füllt die Fläche (Fojji-Screenshot: kurze Seiten auch zu ca. 50–60 % leer, das Hintergrundbild füllt sie) | 1000 × 680 fest | Höhe der längsten Seite; kurze Seiten zu ca. 60 % leer (v3.0-Screenshot); jetzt ziehbar | schwach |
| Deckkraft | deckend | 0,95 | 0,95, die Welt scheint durch | klein, aber sichtbar |
| Linien und Schärfe | 1 Bildschirmpixel (Fojji `PixelLine`) | 1 px CSS | Tooltip-Rand 14 und 1-px-Rahmen ohne Pixelrundung; bei UI-Skalierung 0,64 verschwommen oder doppelt | mittel |
| Live-Vorschau | Fojji: Umschalter, endet beim Seitenwechsel | Umschalter | Umschalter (LT-655, erledigt) | gleichwertig |

---

### 4. Verbesserungen mit Werten, priorisiert

Rangfolge = Wirkung / Aufwand. Alle Farben laufen über `Theme.COLORS`, damit die vier Presets erhalten bleiben. Wo ein Vorschlag eine Regel aus DESIGN.md oder §8.3.8 berührt, steht das dabei.

#### P1: viel Wirkung, wenig Aufwand (Konstanten und Font-Objekte)

1. **Schrift-Hierarchie mit drei Stufen.**
   - Abschnittskopf: `GameFontNormal` → `GameFontNormalLarge` (16, gold), also `Theme.Font("heading")`.
   - `SECTION_HEADER_HEIGHT` 18 → 28; `ROW_SECTION` 24 → 32.
   - Regler-Beschriftung: `GameFontNormal` → `GameFontHighlight` (weiß wie die Haken). Die Wertzahl bekommt die Farbe `textSecondary`.
   - Fenstertitel: `GameFontNormalLarge` (16) statt 12, wie DESIGN.md „Fenstertitel 16/700“ verlangt.
   - Ergebnis: Kopf 16 gold, Beschriftungen 12 weiß, Notizen 12 grau. Die Regel „Minimum 12“ bleibt.
   - Dateien: `LevelTimer_Core/Lib/Widgets.lua` (`CreateSectionHeader`, `CreateSlider`), `LevelTimer_Core/Lib/OptionsBuilder.lua` (Titel, `ROW_SECTION`).
2. **Abstände auf das DESIGN-Raster bringen.**

   | Konstante | alt | neu |
   |---|---|---|
   | `SECTION_GAP` | 8 | 16 (zwischen Gruppen) |
   | `Widgets.CHECKBOX_LABEL_GAP` | 2 | 8 |
   | `ROW_CHECKBOX` | 26 | 28 |
   | `ROW_CHOOSER` | 26 | 28 |
   | `BUTTON_HEIGHT` | 22 | 28 |
   | `ROW_BUTTON` | 30 | 36 |
   | `BUTTON_ROW_GAP` | 6 | 8 |
   | `CHOOSER_TAB_GAP` | 10 | 8 |
   | `SEARCH.ROW` | 18 | 24 |
   | `SEARCH.PADDING` | 6 | 8 |
   | `HIGHLIGHT.PADDING` | 3 | 4 |
   | `SIDEBAR_ROW` | 28 | 32 |

   - Zeilen 28 = DESIGN „Controls kompakt“. Mit 32 statt 28 würden die Seiten um ca. 23 % höher; 28 ist der Kompromiss.
   - Datei: `LevelTimer_Core/Lib/OptionsBuilder.lua:68-135`, `Widgets.lua:91`.
   - Achtung: `UI/Options` rechnet mit `CHECKBOX_LABEL_GAP` (Kommentar dort), also den Haken-Test-Scenario mitlaufen lassen.
3. **Breiten begrenzen statt die volle Breite zu füllen.**
   - Regler höchstens 280 breit (Blizzard 250 plus Wert). Der Regler steht in einer Spalte des zweispaltigen Rasters, nicht über die ganze Seite.
   - Knöpfe „Vorschau“ und Voreinstellungen bekommen die Breite ihres Texts (`Widgets.SetButtonText(button, text, BUTTON_ROW_MIN_WIDTH)`) statt der Zeilenbreite.
   - Fuß: Knöpfe rechtsbündig mit Textbreite, genau ein Primärknopf („Layout bearbeiten“, `SetPrimary(true)`), wie im Dummy und DESIGN.md „Ein Primärbutton rechts unten“.
   - Keine feste Breite für Text, nur für den Regler-Balken. fr/es bleiben also sicher.
   - Dateien: `OptionsBuilder.lua` (`AddSlider`, `addFramePreview`, Fußzeile), `UI/Options/Window.lua`.
4. **Einstellungsfenster deckend: Alpha 0,95 → 1.**
   - Dateien: `UI/Options/Core.lua:12`, `BattleTime/UI/Options.lua:14`.
5. **Symbole beruhigen.**
   - Nicht aktive Reiter und Zeilen der Seitenleiste zeigen das Symbol entsättigt mit 0,64 Deckkraft (`texture:SetDesaturated(true)`, `SetVertexColor(1,1,1,0.64)`).
   - Der aktive Eintrag zeigt das Symbol in voller Farbe. Das entspricht Fojjis `TONE_ALPHA`, nur mit Blizzard-Symbolen.
   - Ohne neue Grafiken; `SetDesaturated` gibt es in allen Flavors (vor der Umsetzung im forever-Code prüfen).
   - Datei: `Widgets.lua` (`CreateTab` → `paint`).

#### P2: mittlerer Aufwand, schließt die Stil-Lücke

6. **Eine einzige Formensprache: flache Steuerelemente aus den DESIGN-Tokens.**

   | Element | heute | neu |
   |---|---|---|
   | Haken | `UICheckButtonTemplate` | Kästchen 16 × 16 mit Grund `#111`, 1-px-Rand `#555`; an: Füllung im Akzent mit 0,85 und weißem Haken-Glyph; Hover: Rand im Akzent. Ganze Zeile klickbar mit Hover-Grund im Akzent bei 0,06 |
   | Regler | `UI-SliderBar` | Spur 6 hoch `#111` mit 1-px-Rand `#555`, Füllung im Akzent 0,85, Daumen 10 × 16 weiß, Mausrad (wie Fojji `W.Slider`) |
   | Eingabe und Suche | `InputBoxTemplate` | Höhe 28, Grund `#111`, Rand `#555`, Innenabstand 8 |
   | Schließen | rotes Blizzard-X | 24 × 24 flach mit X-Glyph (wie im Dummy) |

   - Dateien: `Widgets.lua` (`CreateCheckbox`, `CreateSlider`, `CreateCloseButton`), `OptionsBuilder.lua` (`AddTextInput`, `TEXT_INPUT_BORDER` entfällt, Suchfeld), `LevelTimer_Core/Lib/Dropdown.lua`.
   - Risiko: HUD-Fenster mit eigenen Haken oder Reglern ändern ihr Aussehen mit. Vorher Aufrufer prüfen (`query_graph callers_of CreateCheckbox`).
   - Regel: Das revidiert §8.3.8 („Pillen-Schalter ... weichen vom Blizzard-Look ab“) nicht. Das bleibt ein Kästchen, kein Pillen-Schalter.
7. **Den Farbbruch auflösen: Look des Fensters entweder an DESIGN.md oder an das Preset binden.**
   - Heute: Fenster im Preset `classic` (Navy, Goldbraun, Tooltip-Rand). Dummy und DESIGN.md: neutrales Schwarz mit `#555`.
   - Vorschlag: Das Einstellungsfenster nutzt immer den Panelstil `flat` und die neutralen Knopffarben (`buttonFace` = `#1d1d1d`, `buttonBorder` = `#555`, Auswahl `#3a2e0c`). Akzent und Schrift kommen weiter aus dem Preset.
   - Technik: `Theme.ApplyPanel` bekommt einen optionalen Stil-Parameter, oder das Fenster registriert sich als „flat“.
   - **Entscheidung nötig:** `Theme.DEFAULT` umzustellen träfe alle HUDs. Deshalb nur für Bedienfenster, nicht global. Alternative: DESIGN.md auf das Classic-Navy anpassen und den Dummy umfärben.
   - Dateien: `LevelTimer_Core/Lib/Theme.lua:34-62, 409-430`.
8. **Abschnitte als Karten.**
   - Jeder Abschnitt bekommt eine Fläche `#1d1d1d` (Knopf-Token) mit 1-px-Rand `#333` (Trenner-Token), Innenabstand 12 und Abstand 16 zwischen den Karten.
   - Der Kopf steht in der Karte (16 gold), rechts „n von m an“ in Notizfarbe (gibt es schon).
   - Kein neuer Grauton nötig, beide Tokens existieren. Vorhandenes `Lib/Card.lua` bzw. `Theme.ApplyCard` prüfen und wiederverwenden.
   - Datei: `OptionsBuilder.lua` (Abschnittsaufbau um Zeile 928).
9. **Eine Ausrichtungsspalte je Spalte.**
   - Haken bleiben mit Text rechts. Das ist branchenüblich und hat eine Linie, die Kästchen.
   - Auswahl, Eingabe und Regler: Text links, Element ab einer gemeinsamen x-Linie = längste Beschriftung der Spalte + `COLUMN_GAP` 12 (`Widgets.WidestText` gibt es schon).
   - Regler einzeilig (Text links, Balken, Wert rechts) in 28 statt gestapelt in 44. Das spart Höhe und schafft die Linie.
   - Datei: `OptionsBuilder.lua` (`AddSlider`, `AddDropdown`, `AddTextInput`).

#### P3: größer, ändert die Struktur

10. **Navigation wie im Dummy: Seiten in die Seitenleiste, Unterseiten als Reiter darüber.**
    - Seitenleiste: Breite aus der längsten Beschriftung + Symbol 16 + Innenabstand 2 × 16, mindestens 180. Zeilen 36 (Dummy), aktiver Eintrag mit Auswahl-Grund und Goldmarke links (`tab:SetSidebar` kann das).
    - Unterseiten: Text mit Unterstreichung 2 px (`TabStrip`, nicht `filled`).
    - Das ist der Aufbau von Fojji, ElvUI, Blizzard und Leatrix. Neun Reiter oben brechen in fr/es heute schon die Breite (fitWidth wächst).
    - Regel: **revidiert §8.3.8** „feste Seitenleiste 188 px“, aber nur, wenn die Breite aus den Texten berechnet wird. Dann gilt der Einwand nicht mehr. Der Assistent bleibt unberührt, weil die Reihenfolge gleich bleibt.
    - Dateien: `OptionsBuilder.lua` (`pageTabs`, Seitenleiste), `LevelTimer_Core/Lib/TabStrip.lua`.
11. **Kopf- und Fußleiste als eigene Zonen.**
    - Kopf 40 hoch (DESIGN.md), Fuß 48, jeweils durch einen Trenner `#333` und den Grund `#111` abgesetzt. Der Inhalt behält `#08080a`.
    - Ergibt drei Tonstufen wie bei Fojji, nur mit Tokens.
    - Datei: `OptionsBuilder.lua` (`TABS_TOP`, `CONTENT_TOP`, Fuß).
12. **Pixelgenaue 1-px-Linien.**
    - Linien und Ränder mit `PixelUtil.GetNearestPixelSize(1, scale, 1)` setzen und bei `UI_SCALE_CHANGED` neu rechnen (Fojji `K.PixelLine`).
    - Vorher prüfen, ob `PixelUtil` in Forever und Era existiert (`.cache/wow-ui-source/forever`); ohne `PixelUtil` 1 lassen.
    - Datei: `Theme.lua` (`flatParts`), `Widgets.lua`.
13. **Nicht empfohlen, nur zur Vollständigkeit.**
    - Eigene Schrift wie Fojjis `Numen.ttf`: bringt viel Schärfe. Sie widerspräche aber „Spiel FRIZQT / ARIALN“ und braucht für deDE, frFR und esES Glyphen-Tests. Eher ARIALN für Zahlenwerte testen.
    - Theme-Hintergründe mit Ladebildschirm und Leuchten (Fojji `THEMES.bg`): Kosmetik, Kandidat für später.

#### Reihenfolge-Empfehlung

| Schritt | Punkte | Ergebnis |
|---|---|---|
| 1 | 1 + 2 + 4 | ca. 1 Tag, sofort sichtbar |
| 2 | 3 + 5 | |
| 3 | 7 (Entscheidung) | |
| 4 | 6 + 8 + 9 | eigentlicher Look-Wechsel |
| 5 | 10 | nach einem Dummy-Abgleich |

Nach Schritt 1 einen neuen Screenshot machen: Der v3.0-Screenshot ist die einzige Ansicht des echten Fensters im Repo und veraltet.

---
