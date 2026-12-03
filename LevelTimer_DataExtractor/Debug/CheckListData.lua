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
}
