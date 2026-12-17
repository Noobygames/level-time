-- Daten der Spiel-Checkliste (Debug/CheckList.lua): offene Vikunja-Tickets mit Label "Im Spiel prüfen" (Projekt 5, LT).
-- Eintrag: { id, title, client = "all"|"forever"|"classic_era", triggers = { ... }, steps = { ... }, retry = "JJJJ-MM-TT" }
-- (retry optional, "JJJJ-MM-TT" oder mit Uhrzeit: nach einer Korrektur gelten ältere Ergebnisse, auch "fail", wieder als offen).
-- Trigger (feste Menge, siehe CheckList.lua): login, instance, raid, levelup, questAccept, questTurnIn, lfg, worldmap,
-- combat (nach dem Kampf), death, loot, flight, merchant, trainer, options, history, stream, anywhere.
-- Client: Label "Client: Forever" allein -> forever, nur "Client: Classic Era" -> classic_era, beides oder keins -> all.
-- Umfang: Tickets und Änderungen, die in Release v3.4.0 stecken (Commits von main..v3.4.0), dazu ältere offene Einträge;
-- alle übrigen offenen Tickets bleiben in Vikunja (Label 8). Automatisch prüfbares steht als Debug-Check (/lt debug check).
-- 2026-12-10 auf Raid (LT-708), Cooldown Time und Schlachtfelder gekürzt; die übrigen Einträge bleiben in Vikunja
-- (Label 8) und in der Git-Geschichte dieser Datei.
-- Stand 2026-11-21 (Einträge bis LT-388: 2026-11-17): Schritte und Trigger je Eintrag von Hand aus den Vikunja-Ticketbeschreibungen abgeleitet (konkrete
-- Handlung und Erwartung). Tickets ohne Spieltest (reine Daten-, Code- oder Planungsaufgaben) haben den einen Schritt
-- "Kein Spieltest nötig: im Ticket abschließen" und den Trigger anywhere.
-- Aktualisieren: Tickets mit `project = 5 && done = false && labels in 8` in kleinen Seiten neu lesen (sonst kommen die
-- Beschreibungen komprimiert) und Titel, Client, Trigger, Schritte nachziehen; erledigte Tickets bleiben in
-- LevelTimerDebugLog.checkResults.

local _, X = ...

X.CheckListData = {
  { id = "LT-740", client = "forever", triggers = { "instance", "loot" },
    title = "Real Pickup Forever: Währungs-ID, Beute und Tageswechsel der Reals",
    steps = {
      "Im Spiel /lte check LT740.reals.currency und LT740.reals.reset. Erwartung: matches nennt Angelaufener Lorenhallreal mit currencyID (sonst Währungsseite öffnen, Kategorien aufklappen, erneut prüfen); resetClockLocal = Tageswechsel in Ortszeit des Rechners.",
      "/lt debug log an, in BRD oder Strat (Dungeon ab Stufe 52/55) einen Boss töten und plündern, der Reals fallen lässt, dann /reload und das Log lesen (LOOT_READY: currencies mit Quelle, npcId, lastEncounter; CURRENCY_DISPLAY_UPDATE und CHAT_MSG_CURRENCY).",
      "Erwartung: Währungsplatz hat slotType 3 und Link mit Währungs-ID; ist der Text von CHAT_MSG_CURRENCY geheim, bleibt nur CURRENCY_DISPLAY_UPDATE; zweiten Boss am selben Tag plündern: fällt wirklich nichts mehr?",
    } },
  { id = "LT-708", client = "forever", triggers = { "instance" },
    title = "Raid-Abend: Bosskampf-Mitschnitt",
    steps = {
      "Vor dem Raid nach dem Login /lt debug log (Status: an) und /lte check LT708.raid.capture (api: timeline, castingInfo). Im Raid mehrere Bosskämpfe und einige Trash-Pulls spielen, auch einen Wipe; danach /lte check LT708.raid.capture, /reload oder ausloggen.",
      "Erwartung: kein Lua-Fehler, kein 'script ran too long' im Kampf; Check zeigt fight/ambient, counts mit cast, aura, chat, timeline, health, spawn, death. secrets nennt, was im Kampf geheim war (Antwort ins Ticket). Am PC: make debuglog, Zeilen mit k=begin/end je Versuch (success 1 Kill, 0 Wipe), Dateigröße der SavedVariables prüfen (LevelTimerBossLog).",
      "Zusätzlich: vor dem Pull (noch außer Kampf) /lte check LT708.raid.restrictions und LT708.raid.castIdentity (mit einem Boss oder Trashmob im Ziel, danach im Kampf wiederholen). Nach jedem Boss /lte check LT708.raid.timelineLive, castIdentity, castDetect, bossUnits, targetSwap, bossEmote, auraSound.",
      "Erwartung: timelineLive Schalter und timelineLines/warningLines (vermutlich false/0: Bossleiste als Quelle streichen); castIdentity im Kampf guid secret, aber level/class/canAttack lesbar (sonst Antwort ins Ticket), casts > 0; castDetect: bar/aliasBar/interruptible/kickFlags/aimed/auraEnd > 0, auraAfterCombatSecret 0 (sonst Antwort ins Ticket LT-765); bossUnits: boss1 vorhanden? engage/targetable > 0?; targetSwap: targetLines > 0 und isPlayer lesbar oder secret; Zeilen k=snapshot (Schalter je Versuch), k=restriction (Wechsel mit dt), k=target, cast mit castTime/level/class/guidSecret.",
      "Heute Abend zusätzlich (Plaketten): im Versuch-Ende (k=end, counts) castEv.nameplate vs castEv.target prüfen: kommen UNIT_SPELLCAST_* überhaupt auf Plaketten? Cast-Zeilen mit unit=nameplateN (alias = erste Einheit desselben Wurfs, z.B. target). Fingerabdruck pro Cast: ev (channel/start), interruptible, castTime, level/class, mark, main (target/focus), seq (Nummer je Einheit), gap (Sekunden seit gleichem Zauber: daraus Timer ableiten). Spawn-Zeilen jetzt 0,2 s verzögert: stimmen unit/level/class/hostile/reaction mit dem Gegner überein (vorher nameplate1, Stufe 0, hostile false)? counts plateAdded/plateRemoved je Boss; k=health mit plate=true für Elite-/Boss-Plaketten (nur lesbare Werte: pct oder pctRaw, sonst fehlt die Zeile). Fehlt sie: counts plateSampled/plateBig und secrets healthPct/health zeigen, wo es hakt; Spawn-Zeile hat exists (UnitExists der Plakette im Kampf).",
    } },
  { id = "LT-700", client = "forever", triggers = { "instance" },
    title = "Schlachtfeld: \"Als AFK melden\" ohne Taint (Ursache finden)",
    steps = {
      "Vor dem Schlachtfeld: /console taintLog 1. Im Schlachtfeld (z.B. AV) Weltkarte öffnen, Mitspieler-Pin rechtsklicken, \"Als AFK melden\" wählen; zusätzlich einmal über das Einheitenmenü (Rechtsklick auf Spieler) melden. Danach /reload.",
      "Erwartung: Meldung geht durch, keine ADDON_ACTION_FORBIDDEN/BLOCKED mit LevelTimer. Kommt der Fehler: Datei Logs/taint.log im WoW-Ordner (_forever_) ins Ticket hochladen, sie nennt Datei und Variable. Gegenprobe mit ausgeschaltetem \"Eingeklappte Zielverfolgung merken\" (ab Werk aus).",
    } },
  { id = "LT-725", client = "forever", triggers = { "combat" },
    title = "Cooldown Time: Schocks teilen die Abklingzeit",
    steps = {
      "Als Schamane außer Kampf einen Schock wirken (z.B. Erdschock), dann /lte check LT725.cooldowns.groups.",
      "Erwartung: alle Mitglieder der Gruppe haben gleichen Start und gleiche Dauer; die Leiste zeigt die Schocks als ein Symbol. Weichen sie ab: Gruppe in den Einstellungen auflösen und hier notieren.",
    } },
  { id = "LT-720", client = "forever", triggers = { "combat" }, retry = "2026-12-13 18:00",
    title = "Stapel-Aura: Blitz-Kranz bei Waffe des Mahlstroms",
    steps = {
      "Verstärker-Schamane: außer Kampf und im Kampf Waffe des Mahlstroms von 0 auf 5 Stapel bringen.",
      "Erwartung: der Kranz um die Bildmitte wächst in 5 Stufen, bei 5 Stapeln pulsiert er; nach dem Kampf stimmt die Anzeige weiter; Klicks auf Gegner in der Bildmitte gehen durch (keine unsichtbaren Knöpfe); kein Lua-Fehler.",
      "/lte check LT720.sprites.slots außer Kampf (built=true, Stufen 1-5 und Max je 1) und im Kampf (holderAlpha=1).",
    } },
  { id = "LT-756", client = "forever", triggers = { "login" },
    title = "Cooldown Time: keine Fragezeichen-Symbole",
    steps = {
      "Als Schamane mit Shaman Time Forever den Edit-Modus öffnen (/stf edit), dann /lte check LT756.ct.icons.",
      "Erwartung: Alarm-Reihe und Abklingzeit-Leiste zeigen kein rotes Fragezeichen; ungelernte Fähigkeiten (z.B. Kampfrausch) fehlen in der Vorschau. Die Prüfung nennt unter missing/noIcon die IDs, die der Client nicht kennt: im Ticket notieren.",
    } },
  { id = "LT-754", client = "forever", triggers = { "combat" }, retry = "2026-12-13 18:00",
    title = "Cooldown Time: Zauber auf der Aktionsleiste leuchten",
    steps = {
      "Verstärker-Schamane mit Shaman Time Forever, Blitzschlag und Feuernova auf Blizzards Leisten. /lte check LT754.glow.findButtons (je Regel die Knöpfe).",
      "Außer Kampf und im Kampf Waffe des Mahlstroms auf 4, dann 5 Stapel: erst bei 5 leuchtet Blitzschlag golden (Animation läuft, nicht das ganze Bildraster); Freizaubern lässt Feuernova leuchten. Im Kampf /lte check LT754.glow.containerAnchor.",
      "Klicks auf den leuchtenden Knopf gehen durch (Zauber wird gewirkt, Buff bleibt). Leuchtet Blizzard den Zauber selbst, kein doppeltes Leuchten: /lte check LT754.glow.nativeOverlay.",
      "Im Kampf die Leistenseite wechseln, danach /lte check LT754.glow.combatReanchor (failures 0, blocked 0) und kein Lua-Fehler.",
    } },
  { id = "LT-712", client = "forever", triggers = { "combat" },
    title = "Eingeklappte Buffs: Buff vor dem Pull sofort sichtbar",
    steps = {
      "Buffleiste einklappen, einen Buff aus der Liste (z.B. Wasserschild) vor dem Pull aktiv haben, dann einen Kampf beginnen.",
      "Erwartung: der Buff ist sofort beim Kampfbeginn sichtbar (nicht erst nach der nächsten Aura-Änderung), kein Lua-Fehler; außer Kampf lässt sich die Anzeige weiter ziehen und anklicken (keine unsichtbaren Knöpfe darüber).",
    } },
  { id = "LT-106", client = "forever", triggers = { "combat" },
    title = "Kein Auren-Fehler beim Bosskampf",
    steps = {
      "Einen Dungeon-Boss angreifen (Essen-/Lager-Hinweis an), Kampf zu Ende spielen.",
      "Erwartung: kein Lua-Fehler 'GetAuraDataByIndex(): Auras cannot be accessed when secret'.",
    } },
  { id = "LT-663", client = "forever", triggers = { "combat" }, retry = "2026-12-10",
    title = "Cooldown Time: Aura-Alarme im Kampf",
    steps = {
      "Forever, Schamane, Cooldown Time geladen: /ct (Vorschau 5 s: Symbole und farbige Ränder sichtbar). Dann außerhalb des Kampfs /lte check LT663.auras.alertSecrecy, Wasserschild abfallen lassen (Alarm: rotes Symbol und blauer Rand), wieder wirken.",
      "Kampf beginnen mit Wasserschild, Waffe des Mahlstroms und Freizaubern; im Kampf /lte check LT663.auras.alertContainer. Erwartung: je Regel container=true, failed=false; Freizaubern-Symbol, Leuchten und lila Rand erscheinen mit der Aura; Mahlstrom nur ab 5 Ladungen (gelber Rand); fehlt das Schild im Kampf, erscheint das rote Symbol (Rand bleibt auf altem Stand); Töne bei Freizaubern und Schildverlust (sounds > 0). Melden, welche der ungeprüften Spell-IDs (408505/53817, 16246/12536/16870) stimmen.",
      "Frischer Login direkt in den Kampf (Schamane mit Blitzschlagschild Rang 7): /lte check LT663.auras.combatTrace. Erwartung: ids enthält 324..10432 und 408510, learned enthält die Ränge aus dem Zauberbuch; container=false bis zum Kampfende (Bau nur ohne Sperre), danach container=true. Nach Kampfende Rang-Check: Schild auf, Schild fehlt im Kampf (rotes Symbol) und kommt zurück.",
      "Neuen Rang beim Lehrer lernen (oder Zauberbuch ändern), /lte check LT663.auras.combatTrace: learned enthält die neue ID, ohne dass die Aura gesehen wurde. Im Kampf mit Waffe des Mahlstroms: bei 4 Ladungen keine Leiste/kein Rand, ab 5 gelber Rand und Symbol; ein Ton ab 5 Ladungen kommt nur außerhalb des Kampfs (Blizzard hat keine Stapelschwelle im Ton). Danach /reload und make debuglog: Zeilen 'ct.auraAlerts' mit active-Wechseln und container mode je Kampf.",
    } },
  { id = "LT-696", client = "forever", triggers = { "options" },
    title = "Cooldown Time: Minimap-Knopf, Einstellungen und Reiter in Level Time",
    steps = {
      "Mit Level Time: /reload, /lt: Reiter 'Cooldown Time' nach Battle Time mit 4 Seiten (Alarme, Abklingzeiten, Auren, Töne); /ct öffnet ihn, zweites /ct schließt; ein Schalter bleibt nach /reload. Kein eigener Minimap-Knopf, bis 'Minimap-Knopf anzeigen' an ist. Level Time deaktivieren: /ct öffnet das eigene Fenster, Knopf sichtbar, Linksklick öffnet die Einstellungen.",
      "Seite Alarme: Alarmton-Liste: Schlachtzugswarnung, Bereitschaftscheck und Wecker 2 anhören (müssen Warnruf, Bereitschafts-Gong und Wecker sein, kein Klick), /lte check LT668.sounds.fileIds. Erwartung: jeder Ton spielt, willPlay=true; 'Anzeigen verschieben' bewegt Alarme, Abklingzeit- und Aura-Leiste (mit Beispielsymbolen), Positionen bleiben.",
    } },
  { id = "LT-666", client = "forever", triggers = { "combat" },
    title = "Cooldown Time: Abklingzeit-Leiste",
    steps = {
      "Zauber mit Abklingzeit wirken, außerhalb und im Kampf; Schmuck mit Benutzen-Effekt nutzen; Heiltrank-/Gesundheitsstein-ID auf der Seite Abklingzeiten eintragen, eigenen Zauber per ID und Name hinzufügen, Klassenzauber abhaken; Sortieren und 'nur bei Abklingzeit' an. Checks: /lte check LT666.cd.durationObject (direkt nach dem Wirken, außer und im Kampf), LT666.cd.charges (Zauber mit Ladungen), LT666.cd.barState (im Kampf).",
      "Erwartung: Swipe, farbige Restzeit und Ladungen laufen auch im Kampf, kein globaler Cooldown auf der Leiste, keine Lua-Fehler; außer Kampf Leuchten beim Bereitwerden, Sortierung nach Restzeit, keine Lücken; im Kampf feste Plätze. Melden: welche Klassenzauber fehlen (Rang-IDs aus Classic Era), ob Gegenstands-Abklingzeiten im Kampf geheim sind.",
    } },
  { id = "LT-667", client = "forever", triggers = { "combat" },
    title = "Cooldown Time: Aura-Leiste (Buffs und Ziel-Debuffs)",
    steps = {
      "Außer Kampf ohne Schild-/Rüstungsbuff: abgedunkeltes Platzhalter-Symbol; Buff wirken: Symbol mit Swipe, Zeit, Stapeln. Gegner anvisieren, eigenen DoT wirken: zweite Reihe. Dann Kampf/Bosskampf; /lte check LT667.auras.restriction, LT667.auras.container, LT667.auras.barState je außer und im Kampf.",
      "Erwartung: im Kampf ersetzen Blizzards Symbole die eigenen (Buffs und eigene DoTs, folgen dem Zielwechsel), keine Lua-Fehler; Größe, Abstand, Richtung und 'fehlende anzeigen' wirken außer Kampf. Melden: Buffs der Vorauswahl, die nicht erkannt werden.",
    } },
  { id = "LT-668", client = "forever", triggers = { "combat" },
    title = "Cooldown Time: Aura-Töne",
    steps = {
      "Seite Töne: Blitzschlagschild mit Ton bei Erhalten und Verlieren, Flammenschock mit Ton ab 3 Stapeln (oder eigene Aura per ID). Außer Kampf Schild holen/verlieren, im Kampf wiederholen, Ziel wechseln. /lte check LT668.sounds.registrations (außer und im Kampf), LT668.sounds.targets. Kanal auf Effekte, Lautstärke ändern, Stummschalter testen.",
      "Erwartung: jeder Ton genau einmal, Erhalten/Verlieren auch im Kampf, Stapel-Ton nur außer Kampf; registrations zeigt registered > 0 und covered mit added/removed; im Kampf geänderte Einstellungen wirken erst danach. Melden: ob Verlieren eigener Buffs im Kampf klingt.",
      "Alarmton-Liste (40 Töne in 4 Gruppen): /lte check LT668.sounds.fileIds (missing muss leer sein, sonst fehlen Dateien im Forever-Client), alle Töne in Alarme > Alarmton anhören: stimmt der Name? Danach /lte check LT668.sounds.auraSoundFileId außer und im Kampf (ok=true, soundId gesetzt). Lange Töne (Glocken, Hörner, Stufenaufstieg) als Aura-Ton: werden sie nach 5 s sauber gekappt?",
      "Mit einem Soundpaket-Addon (LibSharedMedia): /lte check LT668.sounds.lsm: present, types (string/number), appended > 0, auraSoundOk=true? Die Gruppe 'Andere Addons' erscheint in der Liste; Pfad-Töne spielen als Probe und als Aura-Ton (auch im Kampf).",
    } },
  { id = "LT-572", client = "all", triggers = { "instance" },
    title = "Erhaltene Ehre zählen",
    steps = {
      "Einstellungen > Hauptfenster: Wert 'Ehre' an, Schlachtfeld spielen oder ehrenhafte Siege holen, danach /lte check LT572.honor.currency.",
      "Erwartung: 'Erhaltene Ehre' steigt um die Ehre aus Siegen und Bonus-Ehre, 'Ehre/h' zeigt einen Wert; Verlauf hat die Spalte Ehre.",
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
  { id = "LT-670", client = "forever", triggers = { "anywhere" },
    title = "Warsongschlucht/Darkspear Islands: Flaggenträger mit Leben",
    steps = {
      "Debug-Log und Schlachtfeld-Fenster an, Warsongschlucht (oder Darkspear Islands) spielen; während beide Flaggen getragen werden (auch im Kampf) '/lte check LT670.bg.carriers' ausführen.",
      "Erwartung: arena1 und arena2 existieren und sind die beiden Träger (Name/Fraktion lesbar oder '<secret>'); im Fenster je ein Balken mit Namen in Klassenfarbe, Füllung in Fraktionsfarbe, Leben bewegt sich mit; der gegnerische Balken leuchtet rot, sobald der Träger unter 50 % fällt.",
    } },
  { id = "LT-671", client = "forever", triggers = { "anywhere" },
    title = "Warsongschlucht: fallen gelassene Flagge mit Rückkehr-Balken",
    steps = {
      "Debug-Log an, Warsongschlucht spielen; wenn ein Träger stirbt und die Flagge liegen bleibt, sofort '/lte check LT671.bg.flagState' ausführen und die Sekunden bis zur Rückkehr der Flagge mitzählen.",
      "Erwartung: Balken 'Flagge am Boden' mit 0:10, der endet, wenn die Flagge zurück an der Basis ist (sonst echte Zeit notieren); im Check zeigt ein Widget state 2 während des Tragens, im log ein 'drop'. Aufheben beendet den Balken, eine Eroberung erzeugt keinen.",
    } },
  { id = "LT-626", client = "forever", triggers = { "anywhere" },
    title = "Alteractal: Rufe der Generäle und Hauptmänner (Pull, Rückzug, Tod)",
    steps = {
      "Debug-Log einschalten, Alteractal bis zum Ende spielen; möglichst einen Pull auf Balinda/Galvangar oder einen General miterleben (auch Abbruch/Rückzug), dann /reload und 'make debuglog'.",
      "Erwartung: Zeilen mit probe LT626.bg.yells (CHAT_MSG_MONSTER_YELL/EMOTE, RAID_BOSS_EMOTE) mit Sprecher und genauem Text für Aggro, Rückzug und Tod von Vanndar, Balinda, Drek'Thar, Galvangar; kein Text ist '<secret>'.",
      "Gesundheit der Generäle: im Alteractal Vanndar, Balinda, Drek'Thar oder Galvangar anvisieren (auch im Kampf, dann Fokus/Maus/Namensplakette) und '/lte check LT626.bg.generalUnit' ausführen.",
      "Erwartung: je Einheit guidSecret/health/healthMax/percent als Wert oder '<secret>', boss nennt den erkannten General; im Schlachtfeld-Fenster erscheint ein Balken mit Prozent, nach dem Wegsehen gedimmt. Ist guidSecret=true, bleibt der General unerkannt (notIdentified=secret).",
    } },
  { id = "LT-602", client = "forever", triggers = { "anywhere" },
    title = "Alarm bei Angriff auf eigene Ziele",
    steps = {
      "Option 'Alarm bei Angriff auf eigene Ziele' an (Standard), Arathibecken, Alteractal oder Darkspear Islands spielen, bis der Feind eine eurer Basen/Türme/Friedhöfe angreift; danach '/lte check LT602.bg.alarm' ausführen.",
      "Erwartung: Chatzeile 'Alarm: <Ziel> wird angegriffen!', Warnton und rotes Blinken des Symbols auf der Schlachtfeld-Karte (Option 'Eigene Schlachtfeld-Karte'), genau einmal je Angriff (Ansage und Kartensymbol zählen als derselbe). Greift ihr selbst an, kommt kein Alarm; ohne Alarm-Zeile stimmt 'points' (owned = true für eure Punkte) nicht: Name der Ansage und des Kartenpunkts vergleichen (LT618.bg.announce).",
    } },
  { id = "LT-599", client = "forever", triggers = { "anywhere" },
    title = "Schlachtfeld-Karte: Flaggenträger als Punkt",
    steps = {
      "In der Warsongschlucht (und Darkspear Islands) mit eigener Karte (Option 'Eigene Schlachtfeld-Karte') spielen, während jemand eine Flagge trägt, auch im Kampf: '/lte check LT599.bg.flag'.",
      "Erwartung: count nennt die Zahl der Flaggen, x/y sind Zahlen (nicht '<secret>'), textureType 'number'; die Flaggenträger erscheinen als Flaggensymbol auf der Karte (drawn). Sind x/y im Kampf '<secret>', fehlt der Punkt dort: dann ist die Technik für Forever nicht nutzbar.",
    } },
  { id = "LT-630", client = "forever", triggers = { "anywhere" },
    title = "Eigene Schlachtfeld-Karte im Fenster und in der Übersicht",
    steps = {
      "Option 'Eigene Schlachtfeld-Karte' an, ein Schlachtfeld betreten, Umschalt+Tab halten und '/lte check LT630.bg.map' ausführen; im Alteractal auch einen General anvisieren.",
      "Erwartung: Kartenbild (tiles > 0) mit Symbolen an den richtigen Stellen (Basen, Türme, Friedhöfe mit Besitzerrand, Restzeit unter umkämpften), Flaggen in der Warsongschlucht, im Alteractal Türme/Friedhöfe-Zähler und Generäle unter der Karte; die gleiche Karte steht rechts in der Umschalt+Tab-Übersicht. Fehlt das Bild (tiles = 0), bleibt der dunkle Grund; Rahmen im Edit-Modus verschiebbar.",
    } },
  { id = "LT-619", client = "forever", triggers = { "anywhere" },
    title = "Siegprognose in Arathibecken und Darkspear Islands",
    steps = {
      "Option 'Schlachtfeld-Anzeige' und 'Siegprognose zeigen' an, Arathibecken (und Darkspear Islands) spielen, während einer Eroberung '/lte check LT619.bg.forecast' ausführen.",
      "Erwartung: scores nennt beide Teams (stimmt mit der Anzeige oben mittig), held/assaults passen zu den Basen auf der Karte, forecast nennt den Sieger mit Zeit und Endstand; Fenster zeigt 'X gewinnt in ~m:ss'. In Darkspear steht der Hinweis 'Raten noch nicht gelernt', bis genug Punkte-Raten gelernt sind (LT621.bg.learned).",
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
      "Im Alteractal zusätzlich: welches Widget trägt die Verstärkung (Text oder Balkenwerte je Fraktion)? BattlegroundStatus.Reinforcements() liest die erste Zahl der ersten beiden Textwidgets (links Allianz, rechts Horde angenommen): stimmt 'Verstärkung' im Fenster nicht, nennt LT595.bg.widgets die echten Texte und ihre Reihenfolge.",
    } },
  { id = "LT-620", client = "forever", triggers = { "anywhere" },
    title = "Schlachtfeld-Verlauf: Endstand und Unentschieden",
    steps = {
      "Eine Partie bis zum Ende spielen und auf der Ergebnistafel (noch im Schlachtfeld) '/lte check LT620.bg.finalScore' ausführen.",
      "Erwartung: teamScores nennt Allianz und Horde (nicht leer, nicht '<secret>'), stored.alliance/horde stimmen nach wenigen Sekunden damit überein; im Verlauf (/bt history) zeigt die Spalte Endstand 'Allianz : Horde'. Sonst meldet LT595.bg.widgets, welches Widget den Stand trägt.",
      "Unentschieden (falls es eins gibt, z. B. gleiche Punkte bei Zeitablauf): Ergebnis erscheint als 'Unentschieden' in neutraler Farbe, Siegquote zählt die Partie als gespielt.",
    } },
  { id = "LT-618", client = "forever", triggers = { "anywhere" },
    title = "Schlachtfeld-Ansagen als exakter Angriffsbeginn",
    steps = {
      "Debug-Log und Option 'Schlachtfeld-Anzeige' an, Arathibecken (oder Alteractal) spielen, mindestens einen Angriff miterleben, danach '/lte check LT618.bg.announce' ausführen (der Wortlaut je Sprache steht auch in den Zeilen LT597.bg.messages und LT626.bg.yells).",
      "Erwartung: recent nennt die Ansagen im genauen Wortlaut, bei Angriffen mit name (Ziel) und attacker; pointNames nennt die Ziele der Karte. Steht bei einer Angriffsansage name leer, fehlt ein Wortstamm oder der Zielname weicht ab: Wortlaut notieren. Der Balken des Ziels beginnt bei der vollen Zeit ohne '~'.",
      "Während eines laufenden Angriffs /reload: der Balken läuft ohne '~' weiter (savedStarts in der Prüfung). Ein Angriff, der schon beim Betreten lief, zeigt die Zeit mit '~'.",
    } },
  { id = "LT-617", client = "forever", triggers = { "anywhere" },
    title = "Darkspear Islands: Eroberungszeit, Knotennamen, Punkte-Rate",
    steps = {
      "Darkspear Islands spielen (Forever), bei einem umkämpften Ziel '/lte check LT617.bg.ds' ausführen, am Ende der Partie noch einmal.",
      "Erwartung: key ist ds; pois nennt die vier Ziele mit Name, textureIndex und Beschreibung (Symbole 16/21/26/31/36 + 1-4 wie in Arathibecken?); secondsLeft leer heißt, das Spiel meldet keine Zeit. widgets zeigt den Punktestand (Doppelbalken?), teamScores nennt beide Teams. Die Eroberungszeit gilt als angenommen (60 s, Anzeige mit '~'), bis drei Eroberungen gelernt sind (LT621.bg.learned: ds); eine deutlich andere gelernte Zeit ist die echte Dauer.",
      "Die englischen Namen der Ziele für geteilte Zeiten (Assist/BattlegroundPoiNames.lua) fehlen noch: id und name aus pois dafür notieren. Flaggen (eine Flagge): kommen mit LT-597.",
    } },
  { id = "LT-621", client = "forever", triggers = { "anywhere" },
    title = "Gelernte Eroberungszeiten und Punkte-Raten",
    steps = {
      "Nach mehreren Partien Arathibecken/Darkspear Islands (Anzeige an, Ansagen erkannt, LT-618) '/lte check LT621.bg.learned' ausführen.",
      "Erwartung: data.capture nennt Proben je Schlachtfeld (höchstens 7, nahe der echten Eroberungszeit), ab/ds ab drei Proben als Wert; data.pace die Raten je Zahl gehaltener Basen (Arathibecken etwa 10 Punkte je 2 s bei einer Basis, mehr bei mehr Basen). Die Werte bleiben nach /reload und Profilwechsel erhalten.",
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
}
