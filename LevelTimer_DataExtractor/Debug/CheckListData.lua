-- Daten der Spiel-Checkliste (Debug/CheckList.lua): offene Vikunja-Tickets mit Label "Im Spiel prüfen" (Projekt 5, LT).
-- Eintrag: { id, title, client = "all"|"forever"|"classic_era", triggers = { ... }, steps = { ... }, retry = "JJJJ-MM-TT" }
-- (retry optional: nach einer Korrektur gelten ältere Ergebnisse, auch "fail", wieder als offen).
-- Trigger (feste Menge, siehe CheckList.lua): login, instance, raid, levelup, questAccept, questTurnIn, lfg, worldmap,
-- combat (nach dem Kampf), death, loot, flight, merchant, trainer, options, history, stream, anywhere.
-- Client: Label "Client: Forever" allein -> forever, nur "Client: Classic Era" -> classic_era, beides oder keins -> all.
-- Umfang: Tickets und Änderungen, die in Release v3.4.0 stecken (Commits von main..v3.4.0), dazu ältere offene Einträge;
-- alle übrigen offenen Tickets bleiben in Vikunja (Label 8). Automatisch prüfbares steht als Debug-Check (/lt debug check).
-- Stand 2026-11-21 (Einträge bis LT-388: 2026-11-17): Schritte und Trigger je Eintrag von Hand aus den Vikunja-Ticketbeschreibungen abgeleitet (konkrete
-- Handlung und Erwartung). Tickets ohne Spieltest (reine Daten-, Code- oder Planungsaufgaben) haben den einen Schritt
-- "Kein Spieltest nötig: im Ticket abschließen" und den Trigger anywhere.
-- Aktualisieren: Tickets mit `project = 5 && done = false && labels in 8` in kleinen Seiten neu lesen (sonst kommen die
-- Beschreibungen komprimiert) und Titel, Client, Trigger, Schritte nachziehen; erledigte Tickets bleiben in
-- LevelTimerDebugLog.checkResults.

local _, X = ...

X.CheckListData = {
  { id = "LT-104", client = "all", triggers = { "combat" }, retry = "2026-11-17",
    title = "Kill-Quest-Markierung",
    steps = {
      "Questziele markieren und Namensplaketten an, zu Questgegnern laufen, Größe-Regler verstellen.",
      "Erwartung: gelbes Ausrufezeichen links neben dem Lebensbalken, so hoch wie der Balken, kein Überlappen; mit Plater Fallback über der Plakette.",
    } },
  { id = "LT-125", client = "forever", triggers = { "anywhere" }, retry = "2026-11-17",
    title = "Schlafsack-Timer",
    steps = {
      "Forever: 'Gemütlichen Schlafsack' benutzen, dann /schlafen (unter 3 und mit 3 Stapeln Gut erholt); zwischendurch aufstehen.",
      "Erwartung: Karte zählt 180 s bzw. 60 s, Hinweise 'Gut erholt xN/3' und 'Fertig ausgeruht!', Aufstehen: 'Ausruhen abgebrochen'.",
    } },
  { id = "LT-303", client = "all", triggers = { "history" }, retry = "2026-11-17",
    title = "Mehr Icons in unseren Fenstern (bevorzugt Client-Icons/Atlas)",
    steps = {
      "Verlauf, Dungeon-Runs, Rückblick, Hinweisfenster und /lt setup öffnen.",
      "Erwartung: jedes Fenster hat ein Symbol vor dem Titel.",
    } },
  { id = "LT-388", client = "forever", triggers = { "options" }, retry = "2026-11-21",
    title = "Beyond Ultra Grafik: Wetter, Wasserwellen, Sonnenstrahlen, HDR, Pause in Instanzen",
    steps = {
      "Einstellungen > Oberfläche > Unterseite Grafik & Ton, ganz unten (nur Forever): Beyond Ultra an, Wetter/Wasserwellen/Sonnenstrahlen-Regler ändern (FPS beobachten), Seite aus; mit HDR-Monitor HDR an/aus; 'Pause in Instanzen' an, Dungeon betreten/verlassen; /lte check LT388.graphics.cvars.",
      "Erwartung: Änderung sichtbar, aus = Originalwerte zurück; im Dungeon Standardwerte, draußen wieder die eigenen; Check: missing leer.",
    } },
  { id = "LT-405", client = "all", triggers = { "instance", "options" },
    title = "Dungeon-Recap während des Laufs und Setup-Assistent-Schalter",
    steps = {
      "In einem Dungeon mit laufendem Tracker links auf den Tracker klicken (ohne Ziehen), dann /lt recap run, dann im Run-Fenster den Knopf Recap; /lte check LT405.recap.run.",
      "Erwartung: jedes Mal öffnet sich der Recap mit dem Zwischenstand des laufenden Laufs; Ziehen des Trackers öffnet ihn nicht; im Setup-Assistent gibt es die Schalter für Dungeon-Guide und Recap.",
    } },
  { id = "LT-411", client = "forever", triggers = { "worldmap" },
    title = "Dungeonquests: Alle markieren über mehrere Zonen, Karte öffnet einmal",
    steps = {
      "Hinweisfenster für Dungeonquests öffnen (Quests aus mehreren Zonen), 'Alle markieren' klicken; /lte check LT411.dungeonQuests.markAll.",
      "Erwartung: Kartenpunkte für alle Einträge in allen Zonen, die Weltkarte öffnet genau einmal (Elternkarte bei mehreren Zonen).",
    } },
  { id = "LT-416", client = "all", triggers = { "combat", "options" },
    title = "Elite-Einblendung, Hinweisfenster unter der Maus, Abklingzeit-Zahlen",
    steps = {
      "Allein einen Elite-Gegner töten, danach dieselbe Art erneut innerhalb von 5 Minuten; in einer Gruppe und in einem Dungeon Elites töten; /lte check LT416.alerts.eliteGate. Außerdem Maus über ein Hinweisfenster halten und Namensplaketten mit Abklingzeit-Zahlen ansehen (Forever).",
      "Erwartung: Elite-Banner nur allein und je Gegnerart höchstens alle 5 Minuten; das Hinweisfenster bleibt unter der Maus stehen; keine Lua-Fehler durch Abklingzeit-Zahlen an Plaketten; Questreste enthalten keine Handwerkswaren (/lte check LT416.cleanup.leftoversTitles).",
    } },
  { id = "LT-401", client = "all", triggers = { "instance", "raid" },
    title = "Dungeon-Tracker: Porträtrahmen, Zeilenabstand, Bosse ausgeklappt",
    steps = {
      "Dungeon mit 7-8 Bossen betreten, Tracker ansehen; danach einen Schlachtzug mit mehr als 8 Bossen (z. B. Geschmolzener Kern).",
      "Erwartung: goldener Rahmen ums Boss-Porträt, sichtbar mehr Zeilenabstand, im Dungeon alle Bosse gelistet; im Schlachtzug nur besiegte und der nächste plus '+N weitere'.",
    } },
  { id = "LT-321", client = "forever", triggers = { "instance" },
    title = "Forever-Dungeon: Boss-Kills werden gezählt",
    steps = {
      "Einen Forever-5er (z. B. Scharlachrotes Kloster) spielen, Bosse anvisieren, nach jedem Boss die Fortschrittsanzeige prüfen; am Ende /lte check.",
      "Erwartung: Fortschritt zählt jeden Boss genau einmal, Splits sind gefüllt; LT321.bossKills.sources zeigt die zählende Quelle und ob encounterStart/encounterEnd/bossKill > 0 sind.",
    } },
  { id = "LT-349", client = "all", triggers = { "combat" }, retry = "2026-11-21",
    title = "Wasserschild-Ladungen bei ein- und ausgeklappter Buffleiste",
    steps = {
      "Schamane mit Wasserschild: Buffleiste ausgeklappt ansehen und Tooltip der Option lesen; Leiste einklappen; dann einen Übungsdummy angreifen.",
      "Erwartung: ausgeklappt keine eigene Anzeige (Tooltip sagt warum), eingeklappt Wasserschild mit Ladungen und Restzeit hinter dem letzten Buff, auch im Kampf.",
    } },
  { id = "LT-392", client = "forever", triggers = { "lfg", "instance" },
    title = "Gruppensuche: Mitspieler merken, bewerten, Abbrecher",
    steps = {
      "Mit 1-2 Spielern gruppieren, /lt lfg, Reiter Mitspieler: Klick wechselt + / - / leer. In einer Instanz verlässt ein Mitglied die Gruppe; zwischendurch einen Ladebildschirm durchlaufen. Reiter Suchen: Gruppe dieses Leiters ansehen.",
      "Erwartung: Namen erscheinen, nach dem Verlassen steht '!' und 'ging früh: 1 x', Ladebildschirme markieren niemanden, eigenes Verlassen auch nicht; das Zeichen steht in der Suche vor dem Leiternamen und bleibt nach /reload.",
    } },
  { id = "LT-403", client = "forever", triggers = { "instance" },
    title = "Krol'dok: Bossmann Toof als Boss",
    steps = {
      "Mit Debug-Log (/lt debug log) Feste Krol'dok bis nach Bossmann Toof spielen, danach /lte check.",
      "Erwartung: im Debug-Log steht bei Toof ein ENCOUNTER_START/ENCOUNTER_END mit Encounter-ID (Antwort ins Ticket), sonst keine Encounter-Zeile.",
    } },
  { id = "LT-106", client = "forever", triggers = { "combat" },
    title = "Kein Auren-Fehler beim Bosskampf",
    steps = {
      "Einen Dungeon-Boss angreifen (Essen-/Lager-Hinweis an), Kampf zu Ende spielen.",
      "Erwartung: kein Lua-Fehler 'GetAuraDataByIndex(): Auras cannot be accessed when secret'.",
    } },
  { id = "LT-393", client = "forever", triggers = { "anywhere" },
    title = "Dungeonbilder im Dungeon Guide",
    steps = {
      "Nach dem Login /lte check LT393.dungeonArt.coverage; dann das Dungeonkompendium einmal öffnen und schließen, /reload, Check erneut.",
      "Erwartung: found > 0 und der Guide zeigt Banner-Bilder; sonst steht unter raw, ob Erweiterungen (tiers) und eine erste Instanz geliefert werden (Antwort ins Ticket).",
    } },
  { id = "LT-419", client = "all", triggers = { "anywhere" },
    title = "Freie Taschenplätze am Rucksack und auf der Reagenzientasche",
    steps = {
      "Reagenzientasche ausrüsten (Retail/Forever), Taschen teilweise füllen; Einstellungen > Oberfläche > 'Freie Taschenplätze' an und aus.",
      "Erwartung: an = Rucksack zeigt '(n)' nur für normale Taschen, Reagenzientasche ihre eigene Zahl unten, keine doppelte Zahl; aus = Blizzards Zahl zurück.",
    } },
  { id = "LT-483", client = "forever", triggers = { "options" },
    title = "XP-Leiste ausblenden bleibt nach /reload",
    steps = {
      "Einstellungen > Oberfläche: 'Blizzard-XP-Leiste ausblenden' an, /reload, zehn Sekunden warten, /lte check LT483.xpBar.afterLogin.",
      "Erwartung: Leiste, Rahmen und Trennstriche bleiben weg; das Log zeigt alpha 0 in afterLogin und now.",
    } },
  { id = "LT-421", client = "forever", triggers = { "lfg" },
    title = "Gruppensuche: Reiter Mitspieler neu",
    steps = {
      "Nach einem Dungeon mit Gruppe (am besten mit Rollenabfrage) Gruppensuche > Mitspieler öffnen; Knöpfe + und - klicken, Zeile mit der Maus berühren.",
      "Erwartung: Klassensymbol, Name in Klassenfarbe, Rollensymbol; zweite Zeile 'Dungeon · Zeit'; aktiver Knopf farbig, noch einmal = weg; Tooltip mit Stufe, Klasse, Rolle, Dungeon.",
    } },
  { id = "LT-553", client = "all", triggers = { "trainer" },
    title = "Waffenmeister von Klassenlehrern unterscheiden",
    steps = {
      "Mit laufendem Log (/lt debug log) einen Waffenmeister und danach den eigenen Klassenlehrer öffnen, dann /lte check LT553.trainer.kind.",
      "Erwartung: das Log zeigt je Lehrer trainerType, tradeskill, NPC-GUID und die ersten Zeilen; kein Fehler. Die Auswertung geschieht aus dem Log.",
    } },
  { id = "LT-556", client = "forever", triggers = { "instance" },
    title = "Gruppensuche: Systemmeldung beim Entfernen durch den Anführer",
    steps = {
      "Mit laufendem Log (/lt debug log) in einer Gruppe: ein Mitglied verlässt sie freiwillig, ein anderes entfernt der Anführer ohne Abstimmung; danach /lte check LT556.lfg.memberRemoved.",
      "Erwartung: das Log zeigt je Verkleinerung der Gruppe die Systemmeldungen davor und danach; kein Fehler. Die Auswertung geschieht aus dem Log.",
    } },
  { id = "LT-554", client = "all", triggers = { "login" },
    title = "Änderungsfenster nach einem Update nicht mitten im Kampf",
    steps = {
      "Im Kampf /reload oder ausloggen und sofort wieder einloggen (Gegner greift weiter an), danach /lte check LT554.changelog.loginCombat.",
      "Erwartung: das Log zeigt lockdown und affectingCombat beim Login und nach wie vielen Sekunden PLAYER_REGEN_DISABLED kam. Die Auswertung geschieht aus dem Log.",
    } },
  { id = "LT-564", client = "all", triggers = { "anywhere" },
    title = "Hauptfenster mit fester Breite",
    steps = {
      "Leisten-Modus, dann Tabelle und Kacheln: Fensterbreite merken, Gold verdienen (0g auf mehrere Gold), danach /lte check 360.window.layout.",
      "Erwartung: Fenster wird nicht breiter, Einträge der Leiste rücken nicht; im Log ist reserved je Wert mindestens so groß wie die Textbreite.",
    } },
  { id = "LT-565", client = "all", triggers = { "anywhere" },
    title = "„An Twink senden“ schließt mit dem Briefkasten",
    steps = {
      "Briefkasten öffnen, Reiter Versenden, weglaufen bzw. Esc; danach /lte check 450.mail.",
      "Erwartung: Twink-Fenster ist zu (altPanelShown false), sendMailFrame.visible false; Alt-Klick auf Taschen hängt nichts an.",
    } },
  { id = "LT-566", client = "forever", triggers = { "anywhere" },
    title = "Ausrüstungssets in den Taschen markieren",
    steps = {
      "Zwei Ausrüstungssets anlegen (ein Teil in beiden, eins in keinem), Taschen öffnen, danach /lte check LT566.bagSets.setList.",
      "Erwartung: Teil im Set zeigt unten links das Set-Symbol, Teil ohne Set ein gelbes Fragezeichen, Stoff und Tränke nichts.",
      "Maus über ein Teil im Set: genau eine Zeile „Ausrüstungssets: A, B“, keine zweite von Blizzard. Set speichern: Markierungen folgen sofort.",
    } },
  { id = "LT-569", client = "all", triggers = { "instance" },
    title = "Dungeon-Fenster ohne überlappende Texte",
    steps = {
      "Client auf Französisch oder Spanisch stellen (längste Texte), Dungeon mit Bestzeit betreten, ersten Boss töten.",
      "Erwartung Tracker: feste Breite, springt nicht; große Zeile nur die Zeit, darunter klein der Abstand zur Bestzeit; Bosszeilen einzeilig, Splits und Abstände stehen rechts untereinander, nichts liegt auf dem Balken.",
      "/lt runs: Fenster 1000x680, Bosstabelle einzeilig, ganz nach unten scrollen zeigt die letzte Beutezeile; Guide (mit Bild) bleibt gleich hoch; Quest-Hinweis höchstens 420 breit, gekürzte Zeilen zeigen den vollen Text im Tooltip.",
    } },
  { id = "LT-570", client = "all", triggers = { "anywhere" },
    title = "Gold-Tooltip in den Taschen",
    steps = {
      "Etwas Gold verdienen und ausgeben, Rucksack öffnen (auch kombinierte Taschen), Maus über Gold, Silber und Kupfer.",
      "Erwartung: Tooltip 'Level Time: <Bereich>' mit Einnahmen und Ausgaben, gleiche Werte wie der Tooltip der Gold-Zeile im Hauptfenster; Bereich wechseln ändert die Werte.",
    } },
  { id = "LT-571", client = "all", triggers = { "instance" },
    title = "Hauptfenster auf Höchststufe nur in Instanzen",
    steps = {
      "Auf Höchststufe: Einstellungen > Hauptfenster > Sichtbarkeit 'Immer', 'Auf Höchststufe' = 'Nur in Instanzen'.",
      "Erwartung: draußen kein Hauptfenster; in Dungeon und Schlachtfeld sichtbar; nach dem Verlassen wieder weg. 'Wie beim Leveln' zeigt es wieder immer.",
    } },
  { id = "LT-572", client = "all", triggers = { "instance" },
    title = "Erhaltene Ehre zählen",
    steps = {
      "Einstellungen > Hauptfenster: Wert 'Ehre' an, Schlachtfeld spielen oder ehrenhafte Siege holen, danach /lte check LT572.honor.currency.",
      "Erwartung: 'Erhaltene Ehre' steigt um die Ehre aus Siegen und Bonus-Ehre, 'Ehre/h' zeigt einen Wert; Verlauf hat die Spalte Ehre.",
    } },
  { id = "LT-573", client = "all", triggers = { "combat" },
    title = "Kritische Treffer und Crit-Rekord",
    steps = {
      "Einstellungen: Wert 'Kritische Treffer' und Einblendung 'Neuer Crit-Rekord' an. Allein ohne Begleiter einige Gegner bekämpfen (Nahkampf und Zauber), dazu eine Selbstheilung; danach /lte check LT573.crits.secret.",
      "Erwartung: Crits und Crit-Quote steigen; in Classic Era auch höchster Crit und Rekord mit Zaubername, Einblendung erst beim Schlagen des alten Rekords. Forever: Check zeigt, ob der Betrag geheim war (dann bleibt der höchste Crit '-').",
    } },
  { id = "LT-580", client = "forever", triggers = { "instance" },
    title = "Stratholme: Flügel am Eingang erkennen",
    steps = {
      "Durch den Dienstboteneingang (Östliche Pestländer ~44,19) Stratholme betreten, danach /lte check 493.instances.wing.",
      "Erwartung: Tracker zeigt nur die Untot-Seite, erster Boss Nerub'enkan; Check: entrance = { mapID 329, wing 2 }, wing = 2. Gegenprobe Haupttor: wing = 1.",
    } },
  { id = "LT-581", client = "forever", triggers = { "instance" },
    title = "Echte Rare erst nach dem Kill im Tracker",
    steps = {
      "Stratholme Lebend oder Ruinen von Lordaeron betreten.",
      "Erwartung: Skul, Forresten bzw. Lordaeron Captain fehlen im Tracker, Ezra Grimm ist sichtbar; nach dem Kill eines Rares erscheint er mit Haken.",
    } },
  { id = "LT-582", client = "all", triggers = { "instance" },
    title = "Dungeon-Recap übersichtlicher",
    steps = {
      "Mitten im Lauf Linksklick auf den Tracker; nach dem Endboss den Recap ansehen (Reiter Beute und Gruppe überfahren).",
      "Erwartung: Zwischenstand-Titel mit nächstem Boss; danach max. 4 Highlights, im Fuß nur 'Run-Fenster', MVP-Symbol lädt, Beute-Zeilen mit Item-Tooltip, nichts abgeschnitten (auch fr/es).",
    } },
  { id = "LT-583", client = "all", triggers = { "instance", "history" },
    title = "Tracker kompakt, Lauf-Fenster aufgeräumt",
    steps = {
      "Dungeon mit mehr als 4 Bossen: Tracker überfahren (auch im Kampf), 2 Bosse töten; danach /lt runs öffnen.",
      "Erwartung: goldener Rahmen, im Kampf kein Tooltip, Tracker zeigt letzten Kill, nächsten Boss, besiegte Rare, '+N weitere'; Lauf-Fenster: 'läuft'/'-' im laufenden Lauf, 4 Kacheln, Recap-Knopf im Detailkopf.",
    } },
  { id = "LT-584", client = "all", triggers = { "lfg" },
    title = "Gruppensuche vereinfacht",
    steps = {
      "Gruppensuche öffnen, suchen, Gruppe und Einzelspieler wählen, 'Weitere Filter' und 'Erweitert' öffnen, alles wegfiltern, Reiter Kontakte und Eigene Gruppe ansehen.",
      "Erwartung: ein Knopf (Flüstern/Einladen) im Seitenfenster, Filter neben der Liste, 'n ausgeblendet' + Zurücksetzen, Suchen grau während der Suche, 3 Reiter, Rollenabfrage in Eigene Gruppe; fr/es ohne Überlappung.",
    } },
  { id = "LT-585", client = "all", triggers = { "anywhere" },
    title = "Hauptfenster: Bereich wechseln, Shift+Rechtsklick, Kompakt mit großer Zeit",
    steps = {
      "Layouts Kompakt, Text und XP-Balken: auf die Bereichszeile klicken; Shift+Rechtsklick auf Hintergrund, Session- und Instanz-Reiter; Kompakt mit 'Große Zeit'; Leiste mit vielen Werten; Einnahmen-Zeile überfahren; Edit-Modus öffnen.",
      "Erwartung: Klick schaltet Level/Session/Instanz (XP-Balken links zeigt Bereich); Shift+Rechtsklick fragt immer nach; Leiste bricht bei 60 % um; Einnahmen eine Zeile, Aufteilung im Tooltip; 'Fertig' golden rechts; alter Spielstand mit Uhr-Layout ist Kompakt + große Zeit; fr/es ohne Überlappung.",
    } },
  { id = "LT-586", client = "all", triggers = { "history" },
    title = "Historie: großes Fenster, Charakter-Auswahl, Spalten-Vorlagen",
    steps = {
      "/lt history: Charakter-Auswahl, Menü '…', Level- und Session-Chips, Spalten unten rechts, Graphen-Auswahl, '?' an Tabellen; Level-Up-Vorschau mit Schließen-Knopf und Dungeon-Zeile; Rückblick öffnen; Changelog öffnen.",
      "Erwartung: ca. 1000x690 mit 24-px-Zeilen ohne Überlappung (fr/es); Löschen nur über '…' mit Rückfrage; Chips schalten Spalten; Kernspalten (Gold, Kills, Tode, Bosse) sichtbar; Level-Up schließt per X, Dungeon-Zeile öffnet den Guide; Symbole im Rückblick laden.",
    } },
  { id = "LT-587", client = "all", triggers = { "options" },
    title = "Einstellungen: Einfach-Modus, Zeit-Anzeigen, '?' an Abschnitten, Assistent",
    steps = {
      "Einstellungen in 'Einfach' durch alle Reiter klicken, dann 'Erweitert'; '?' an Abschnittsköpfen überfahren; Fußleiste ansehen; /lt setup durchklicken.",
      "Erwartung: je Seite nur wenige Hauptschalter; Reiter 'Zeit-Anzeigen' (Retail nur Reisen); Höhe höchstens 680 und scrollt; Fuß nur 'Layout bearbeiten' (golden) und 'Zusammenfassung'; Assistent 11 Schritte, 'Assistent beenden', Schritt 'Optik' und 'Fertig'; fr/es nicht zu breit.",
    } },
  { id = "LT-588", client = "all", triggers = { "instance", "combat" },
    title = "Dungeon Guide und Erinnerungen ruhig im Kampf",
    steps = {
      "Neuen Charakter ohne gespeicherte Positionen einloggen; Dungeon betreten (Guide öffnet rechts), Kampf beginnen; Titel und Seitentitel anklicken; 'Seite teilen' in Gruppe; Erinnerung im Kampf auslösen (z.B. Level-Up mit Lehrer); Aggro-Warnung im Kampf; Dungeonquest-Hinweis: Zeile klicken, Shift+Klick, Umschalter.",
      "Erwartung: Einblendung/Hinweisfenster überlappen nicht das Hauptfenster; Guide klappt im Kampf auf den Kopf und danach auf; Erinnerungen erst nach dem Kampf, Aggro sofort; Zeilenklick öffnet keine Karte, Shift+Klick schon; Schiffszeiten wie '1m 23s'.",
    } },
  { id = "LT-589", client = "all", triggers = { "anywhere" },
    title = "Level Time Goals: Liste links, Formular rechts",
    steps = {
      "/sg: Seite Ziele, Ziel anlegen, laufende Zeile klicken und rechtsklicken, Auswahlfelder öffnen; Bingo 'Alle leeren'; Rad-Seite; Sammlung '?'.",
      "Erwartung: 960 breit, 'Ziel hinzufügen' golden unten rechts; Klick bearbeitet, Rechtsklick-Menü mit Teilen/Aufgeben (Rückfrage); Auswahlfelder als Liste; Bingo fragt nach; nichts überlappt in de/fr/es.",
    } },
  { id = "LT-592", client = "all", triggers = { "anywhere" },
    title = "Schlachtfeld-Anzeige: Wartezeit, Vorbereitung, Dauer, Ziele",
    steps = {
      "Einstellungen > Zeit-Anzeigen > Schlachtfeld: 'Schlachtfeld-Anzeige' einschalten; für ein Schlachtfeld anmelden und die Zeile mit Wartezeit ansehen; Alteractal, Arathibecken und Warsongschlucht betreten: Vorbereitung, laufende Dauer, bei umkämpfter Basis bzw. Friedhof die Ziel-Zeile; am Ende den Sieger. Dazu mit umkämpftem Ziel '/lte check LT592.bg.status'.",
      "Erwartung: Wartezeit als 'Karte: Warten m:ss / ~m:ss' (ohne Schätzung nur die bisherige Zeit); in der Vorbereitung Countdown bis zum Start, danach 'Läuft: m:ss'; Ziel-Zeilen mit Restzeit nur, wenn die Prüfung 'timed' = true für den Punkt meldet (sonst fehlen sie, kein Fehler); nach dem Ende 'Beendet: <Fraktion> gewinnt'; außerhalb von Schlachtfeld und Warteschlange ist das Fenster verborgen; Classic Era ohne Dauer und Ziele.",
    } },
  { id = "LT-593", client = "all", triggers = { "anywhere" },
    title = "Schlachtfeld-Übersicht: Rangliste bei gehaltenem Shift+Tab",
    steps = {
      "Ein Schlachtfeld betreten, Shift+Tab halten, auf die Spaltenköpfe (Schaden) klicken, Zeilen rot/blau nach Fraktion und die eigene Zeile golden und oben angeheftet (auch beim Scrollen) prüfen, dann '/lte check LT593.bg.overview' ausführen.",
      "Erwartung: Übersicht nur solange Shift+Tab gehalten wird, Tab wechselt weiter das Ziel; Fraktions-Filter wirkt; Sortierung ändert die Reihenfolge, zweiter Klick kehrt sie um; Werte sichtbar (auch geheime); eigene Zeile golden; Prüfung meldet scoreCount, firstDamageSecret und tabOverrideActive = true; Classic Era ohne Übersicht.",
    } },
  { id = "LT-600", client = "all", triggers = { "anywhere" },
    title = "Schlachtfeld-Anzeige: Marken und Zuwachs der Sitzung",
    steps = {
      "Mit Ehrenmarken im Beutel (oder Bank) ein Schlachtfeld betreten, Schlachtfeld-Anzeige und 'Marken zeigen' an; eine Marke hinzugewinnen, eine ausgeben; danach '/lte check LT600.bg.marks'.",
      "Erwartung: Zeile 'Marken: WSG 12 · AB 7 ...' nur mit Marken; nach Gewinn 'Diese Session: +N Marken' (Ausgeben senkt es nicht), nach 5 Minuten im Schlachtfeld mit Rate je Stunde; Prüfung zeigt Namen der drei Gegenstände; bei Forever 'markCurrencies' nicht leer = Marken sind dort Währung (dann Zählung umstellen).",
    } },
  { id = "LT-596", client = "all", triggers = { "anywhere" },
    title = "Schlachtfeld-Verlauf: Partie wird einmal mit Endwerten gespeichert",
    steps = {
      "Eine Schlachtfeld-Partie bis zum Ende spielen (im Schlachtfeld bleiben, Rangliste kurz öffnen), danach Verlauf > Journal > Schlachtfelder und Auswertung > Schlachtfeld-Bilanz öffnen und '/lte check LT596.bg.history' ausführen.",
      "Erwartung: genau ein Eintrag je Partie (auch nach Verlassen und nochmaligem Öffnen); Ergebnis Sieg/Niederlage stimmt; Dauer plausibel; Werte, die am Ende geheim waren, stehen als '-' (Prüfung: missingFields); Marken = Zuwachs der Partie; Era: Werte aus GetBattlefieldScore.",
    } },
  { id = "LT-597", client = "all", triggers = { "anywhere" },
    title = "Schlachtfeld-Systemmeldungen: Wortlaut je Client",
    steps = {
      "Debug-Log einschalten, Warsongschlucht spielen, Flaggen aufnehmen, fallen lassen und erobern abwarten, dann /reload und 'make debuglog'.",
      "Erwartung: Zeilen mit probe LT597.bg.messages (höchstens 200 je Sitzung) für CHAT_MSG_BG_SYSTEM_ALLIANCE/HORDE/NEUTRAL mit dem genauen Text und der Karte; kein Text ist '<secret>'.",
    } },
  { id = "LT-622", client = "forever", triggers = { "anywhere" },
    title = "Schlachtfeld bereit: Restzeit-Balken und Ton bei 10 Sekunden",
    steps = {
      "Für ein Schlachtfeld anmelden, Battle-Time-Fenster offen lassen und warten, bis 'Betreten' angeboten wird; nicht sofort betreten.",
      "Erwartung: oberste Zeile 'Bereit: <Karte>' mit grünem Balken, der zur echten Restzeit des Blizzard-Dialogs passt (Sekunden, nicht Millisekunden); ab 10 s orange und genau ein Warnton (Option 'Ton bei Schlachtfeld bereit' aus = kein Ton).",
    } },
  { id = "LT-623", client = "forever", triggers = { "anywhere" },
    title = "Geistheiler-Welle: Timer bis zur nächsten Wiederbelebung",
    steps = {
      "Im Schlachtfeld sterben, freilassen und am Geistheiler warten (auch einmal, während ringsum gekämpft wird).",
      "Erwartung: Balken 'Nächste Wiederbelebung' zählt bis zur Welle herunter und springt danach neu an; Wiederbelebung passiert bei 0; Abstand der Wellen ca. 30 s (sonst Balkenlänge anpassen); verschwindet nach der Wiederbelebung.",
    } },
  { id = "LT-628", client = "all", triggers = { "anywhere" },
    title = "Schlachtfeld-Fenster per Klick auf den Kopf einklappen",
    steps = {
      "Im Schlachtfeld auf die Kopfzeile des Battle-Time-Fensters klicken, danach /reload, dann erneut klicken; auch mit anderer UI-Skalierung testen.",
      "Erwartung: eingeklappt nur Titelzeile mit Uhr/Spielstand; Zustand bleibt nach /reload; zweiter Klick klappt aus; Ziehen des Fensters funktioniert weiter; außerhalb des Schlachtfelds nie eingeklappt.",
    } },
  { id = "LT-631", client = "forever", triggers = { "anywhere" },
    title = "Gilden-Warteschlange mit Fojji Core und Battle Time",
    steps = {
      "Mit einem Gildenmitglied, das Fojji Core (Battlegrounds, 'Guild queue' und 'Share my queue' an) nutzt: bei dir 'Eigene Warteschlangen mit der Gilde teilen' an, Debug-Log an, beide für verschiedene Schlachtfelder anmelden, eine Einladung kommen lassen und einmal betreten, einmal ablehnen.",
      "Erwartung: bei dir unter den eigenen Warteschlangen der Name in Klassenfarbe, Schlachtfeld und hochzählende Wartezeit; Einladung als 'bereit' mit Restzeit; beim Fojji-Nutzer erscheinst du im Fenster 'Guild queue' (auch Bereit/Betreten); nach Verlassen der Warteschlange verschwindest du dort binnen Sekunden.",
      "Mit 'An Freunde senden': ein Freund loggt aus, während du wartest; Erwartung: keine Zeile 'Kein Spieler namens ...' im Chat. Ohne eigene Warteschlange erscheinen keine fremden Zeilen (Fenster bleibt zu).",
      "Mit einem Freund mit Battle Time (nicht in der Gilde) 'mit Freunden teilen' an: er sieht deine Warteschlange; im Schlachtfeld und im Kampf geht nichts hinaus (Debug-Log 'bgqueue'/'comm').",
    } },
  { id = "LT-626", client = "forever", triggers = { "anywhere" },
    title = "Alteractal: Rufe der Generäle und Hauptmänner (Pull, Rückzug, Tod)",
    steps = {
      "Debug-Log einschalten, Alteractal bis zum Ende spielen; möglichst einen Pull auf Balinda/Galvangar oder einen General miterleben (auch Abbruch/Rückzug), dann /reload und 'make debuglog'.",
      "Erwartung: Zeilen mit probe LT626.bg.yells (CHAT_MSG_MONSTER_YELL/EMOTE, RAID_BOSS_EMOTE) mit Sprecher und genauem Text für Aggro, Rückzug und Tod von Vanndar, Balinda, Drek'Thar, Galvangar; kein Text ist '<secret>'.",
    } },
  { id = "LT-594", client = "all", triggers = { "anywhere" },
    title = "Eroberungsbalken: Ziele mit Zeit, Klick sendet an die Gruppe",
    steps = {
      "Debug-Log einschalten, Alteractal oder Arathibecken in einer Gruppe spielen und die Eroberungsbalken im Schlachtfeld-Fenster (Option 'Schlachtfeld-Anzeige') beobachten, während ein Turm, Bunker oder eine Basis angegriffen wird.",
      "Auf einen Balken klicken (eine Zeile im Gruppenchat), danach Umschalt+Klick (alle Zeiten in einer Zeile); /reload und 'make debuglog'.",
      "Erwartung: Balken erscheinen bei Angriff und verschwinden bei Eroberung; während der Eroberung läuft die Zeit herunter und die Füllung nimmt ab (sonst zeigt Zeile LT594.bg.pois nur textureIndex ohne seconds: dann meldet das Spiel dort keine Zeit); Klick sendet genau eine Zeile, zweiter Klick binnen 10 s nichts; bei Sperre erscheint die Zeile im eigenen Chat.",
    } },
  { id = "LT-595", client = "all", triggers = { "anywhere" },
    title = "Schlachtfeld-Daten für Punktestand, Flaggen und Gegner",
    steps = {
      "In Arathibecken und Warsongschlucht während des Spiels '/lte check LT595.bg.widgets' ausführen (in WSG, wenn eine Flagge getragen wird).",
      "Einen gegnerischen Spieler ins Ziel nehmen (am besten, während er zaubert) und '/lte check LT603.bg.enemy' ausführen.",
      "Erwartung: LT595 zeigt die Widgets oben mittig mit Text oder Balkenwerten (Punkte, Basen) und in WSG Flaggenpositionen; LT603 zeigt, ob health/healthMax/casting des Gegners lesbar oder '<secret>' sind.",
      "Schlachtfeld-Reiter (Hauptfenster): in einer Partie Reiter Schlachtfeld wählen (oder Einstellung 'Schlachtfeld-Reiter automatisch'), Ehre erhalten (Ehrenhafter Kill), dann '/lte check LT605.bg.mainwindow' ausführen. Layouts Tabelle, Kompakt, Text und Kacheln im Kampf ansehen.",
      "Erwartung LT605: honor wächst mit honorSession (der Ehre-Zähler zählt in der Partie); Zellen mit secret=true zeigen Schaden, Heilung usw. ohne Lua-Fehler, widthReadable=false ist in Ordnung. Fenster springt nicht in der Breite.",
      "Im Alteractal zusätzlich: welches Widget trägt die Verstärkung (Text oder Balkenwerte je Fraktion)? Daraus folgt BattlegroundStatus.Score() für 'Verstärkung: Horde N, Allianz N'; bisher bewusst nicht geraten.",
    } },
  { id = "LT-608", client = "all", triggers = { "login" },
    title = "Basis-Addon Level Time Core",
    steps = {
      "Ordner LevelTimer_Core neben LevelTimer installieren (make install), Client neu starten, mit /console scriptErrors 1 einloggen.",
      "Erwartung: keine Lua-Fehler; Hauptfenster, Einstellungen (/lt), Edit-Modus (/lt edit), Minimap-Knopf und Level Time Goals funktionieren wie vorher; Addon-Liste zeigt 'Level Time Core'.",
      "Level Time Core in der Addon-Liste deaktivieren, neu laden: Level Time meldet die fehlende Abhängigkeit statt Lua-Fehlern. Danach wieder aktivieren.",
    } },
  { id = "LT-611", client = "all", triggers = { "login", "instance" },
    title = "Battle Time als eigenes Addon",
    steps = {
      "make install, Client neu starten: Addon-Liste zeigt Level Time, Level Time Core und Battle Time.",
      "Schlachtfeld betreten. Erwartung: Anzeige, Shift+Tab-Übersicht, Kartenbalken, Reiter Schlachtfeld im Hauptfenster und Historie-Reiter wie vorher, Fensterpositionen erhalten, Edit-Modus verschiebt die Schlachtfeld-Fenster, keine Lua-Fehler.",
      "Battle Time deaktivieren, neu laden: Level Time ohne Fehler, Einstellungen ohne Schlachtfeld-Abschnitt.",
      "Level Time deaktivieren, Battle Time an: Anzeige und Übersicht laufen; nach einer Partie steht ein Eintrag in BattleTimeDB (SavedVariables nach /reload).",
    } },
  { id = "LT-642", client = "forever", triggers = { "anywhere" },
    title = "Schlachtfeld-Fenster: Einklappen übersteht Rahmen-Reset und Profilwechsel",
    steps = {
      "Im Schlachtfeld den Kopf des Battle-Time-Fensters anklicken (eingeklappt), dann im Edit-Modus 'Zurücksetzen' für das Fenster wählen und ein Profil kopieren/importieren.",
      "Erwartung: Das Fenster bleibt eingeklappt (Zustand ist die Einstellung, nicht der Rahmeneintrag); ein aus v4.1.0 gespeicherter eingeklappter Zustand wird beim Login übernommen.",
    } },
  { id = "LT-625", client = "forever", triggers = { "anywhere" },
    title = "Schlachtfeld-Vorschau mit Beispieldaten (/bt preview)",
    steps = {
      "Außerhalb eines Schlachtfelds /bt preview av, ab, wsg, ds eingeben (und den Knopf 'Vorschau mit Beispieldaten' in den Battle-Time-Einstellungen mehrfach klicken); dabei Schalter der Schlachtfeld-Anzeige und Fenstergröße ändern.",
      "Erwartung: Fenster zeigt je Schlachtfeld einen laufenden Beispielstand (av: Türme/Friedhöfe und zwei umkämpfte Ziele, ab/ds: Balken mit herunterlaufender Zeit, wsg: nur Spielstand); Änderungen wirken sofort; Klick auf Balken teilt nichts; Kopfklick klappt ein; /bt preview off, Knopf nach dem letzten oder ein Zonenwechsel beenden die Vorschau; Shift+Tab-Übersicht und Karten-Zeiten bleiben unberührt.",
    } },
  { id = "LT-633", client = "forever", triggers = { "anywhere" },
    title = "Unbekannte Schlachtfelder: geschätzter Eroberungs-Timer (~)",
    steps = {
      "Ein Schlachtfeld ohne eingetragene Eroberungszeit spielen (z. B. Auge des Sturms oder ein neues Forever-Schlachtfeld) und einen Angriff auf einen Punkt beobachten.",
      "Erwartung: umkämpfte Punkte erscheinen als Balken mit Zeit, die mit '~' beginnt (geschätzte Standarddauer 60 s); Zeit vom Spiel (falls geliefert) hat kein '~'; Alteractal/Arathibecken unverändert ohne '~'. Wahre Dauer notieren und melden, falls sie von 60 s abweicht.",
    } },
  { id = "LT-627", client = "forever", triggers = { "anywhere" },
    title = "Schnellmenü am Schlachtfeld-Fenster (Rechtsklick)",
    steps = {
      "Im Schlachtfeld (oder mit /bt preview av) das Battle-Time-Fenster rechtsklicken, in Level Time zusammen mit Battle Time und mit Battle Time allein.",
      "Erwartung: Menü am Mauszeiger mit Schaltern (Warteschlange, Ziele, Marken, Ton), Vorschau, 'Fenster ausblenden' und 'Alle Einstellungen'; Schalter wirken sofort und lassen das Menü offen; Klick daneben, Esc oder zweiter Rechtsklick schließen es; 'Fenster ausblenden' blendet aus und nennt im Chat den Reiter zum Zurückholen; 'Alle Einstellungen' öffnet den Battle-Time-Reiter; Tooltips an jedem Eintrag; Edit-Modus und Ziehen unverändert.",
    } },
  { id = "LT-635", client = "forever", triggers = { "anywhere" },
    title = "Veralteter Level Time Core: Chat-Warnung nach dem Login",
    steps = {
      "Ordner LevelTimer_Core durch eine ältere Version ersetzen (oder in LevelTimer_Core/Core.lua LevelTimerCore.API testweise auf 2 setzen), Client starten.",
      "Erwartung: ca. 5 Sekunden nach dem Login je Addon (Level Time, Battle Time) genau eine rote englische Chatzeile mit der Anweisung, Level Time Core zu aktualisieren und das Spiel neu zu starten; keine Lua-Fehler; mit passendem Core keine Zeile.",
    } },
  { id = "BT-sortarrow", client = "forever", triggers = { "anywhere" },
    title = "Rangliste: Richtung des Sortierpfeils",
    steps = {
      "Im Schlachtfeld Shift+Tab halten, auf die Spalte Schaden klicken, dann noch einmal; die Reihenfolge der Spieler und den Pfeil an der Spalte vergleichen.",
      "Erwartung: erster Klick = größte Werte oben und Pfeil nach unten, zweiter Klick = kleinste oben und Pfeil nach oben; sonst in Battle Time (UI/BattlegroundOverview.lua) sortDescending-Start oder ARROW_COORDS tauschen.",
    } },
  { id = "LT-615", client = "forever", triggers = { "instance" },
    title = "Battle Time: Eroberungszeiten teilen bei Chat-Sperre",
    steps = {
      "Forever, laufendes Schlachtfeld mit Gruppe: (1) zuerst Enter drücken (Chatfeld offen, Kanal selbst wählen), dann auf einen Eroberungsbalken klicken; (2) Chatfeld zu, erneut klicken (nach 10 s); (3) Shift+Klick mit mehreren Zeiten.",
      "Erwartung: (1) nur der Text steht im Chatfeld, Enter schickt ihn in den Instanzchat; (2) Kopierfeld erscheint, Strg+C, im Chat einfügen (Enter): Zeile kommt im Instanzchat an; (3) Zeilen höchstens 255 Zeichen, Kopierfeld zeigt 1/n, Strg+C geht zum nächsten Teil; alle Zeilen kommen im Instanzchat an.",
    } },
  { id = "LT-653", client = "all", triggers = { "options" },
    title = "Einstellungen: geänderte Werte markiert, Rechtsklick setzt eine Einstellung zurück",
    steps = {
      "/lt: je einen Schalter, Regler, eine Auswahl (Reiter) und eine Auswahlliste ändern; Maus aufs Symbol hinter dem Baustein; dann Rechtsklick auf den Baustein bzw. Klick aufs Symbol.",
      "Erwartung: Symbol erscheint nur bei abweichendem Wert, überlappt nichts (auch fr/es); Tooltip 'Geändert' mit 'Standard: …'; Rechtsklick/Klick setzt nur diese Einstellung zurück, Symbol verschwindet.",
    } },
  { id = "LT-654", client = "all", triggers = { "options" },
    title = "Einstellungsfenster: Größe ziehbar, Größe, Position und Seite bleiben",
    steps = {
      "/lt: am Griff unten rechts kleiner/größer ziehen (auch an den Bildschirmrand), Fenster verschieben, eine Unterseite öffnen; /reload, /lt.",
      "Erwartung: nie schmaler als die Texte, höchstens etwa 1000 x 680; Inhalt scrollt; nach /reload gleiche Größe, Position und Unterseite.",
    } },
  { id = "LT-655", client = "all", triggers = { "options" },
    title = "Einstellungen: ausgegraute Optionen erklären sich, Zähler eingeklappter Abschnitte, Vorschau als Umschalter",
    steps = {
      "/lt: Maus über eine ausgegraute Unteroption (z.B. Battle Time bei aus geschalteter Anzeige, Gilden-Teilen ohne Gilde); Abschnitt unter Dungeons einklappen; 'Vorschau' Hauptfenster klicken, Seite wechseln; Battle-Time-Vorschau zweimal klicken, Fenster schließen.",
      "Erwartung: Tooltip mit 'Erst „X“ einschalten.' bzw. 'Du bist in keiner Gilde.'; eingeklappter Kopf zeigt 'n von m an'/'alles aus'; Knopf wird 'Vorschau beenden', Seitenwechsel beendet; Battle Time wechselt das Schlachtfeld, Schließen beendet.",
    } },
  { id = "LT-634", client = "all", triggers = { "options" },
    title = "Einstellungssuche: Tippfehler, Pfeiltasten, letzte Treffer",
    steps = {
      "/lt: 'reperieren' suchen; Pfeil runter/hoch, Enter; Suchfeld erneut anklicken (leer); Text eingeben, Esc, Esc. Mit kleinem Fenster 'en' suchen.",
      "Erwartung: Treffer trotz Tippfehler, gefundene Buchstaben gold, Ort mit Abschnitt; Pfeile wählen umlaufend, Enter springt; leeres Feld zeigt die letzten Treffer; erstes Esc leert, zweites schließt; die lange Liste bleibt lesbar (ragt notfalls übers Fenster).",
    } },
}
