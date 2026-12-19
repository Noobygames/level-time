'use strict';
// Audit-Daten: Inventar, Scores, Hotspots, Mappings. Jede Aussage hat eine Datei-/Zeilenangabe oder eine Messung
// (pipeline/reports/validation.json, docs/clickdummy/project/options-data.json, Screenshots in assets-before/).

window.CATEGORIES = [
  'Freiheit von AI-Slop & Handwerk',
  'Suite-Konsistenz, Raster & Pixel',
  'Menü-Architektur & Informationshygiene',
  'Userführung & Live-Vorschau',
  'Klassenfantasie & Art-Identität',
  'Stapel-Auren vs. Blizzard',
  'Kampf-Lesbarkeit < 150 ms',
  'Architektur, Pipeline & Zukunft',
];

// Scores 0..5 je Kategorie; null = Kategorie trifft auf das Addon nicht zu.
window.SUITE_SCORE = [3, 3, 2, 3, 2, 2, 2, 3];

window.ADDONS = [
  {
    id: 'LevelTimer', name: 'Level Time', toc: 'LevelTimer.toc', folder: 'Repo-Wurzel (Core/, UI/, History/, Tracking/, Speedrun/, Assist/, Lib/)',
    framework: 'LevelTimer_Core eingebettet (OptionsBuilder, Widgets, Theme), Core/Bootstrap.lua', lua: 359,
    menus: '10 Einstellungsreiter mit 376 Controls (281 Checkboxen; 162 als advanced oder abhängig markiert) plus 72 Abschnittsköpfe und 12 Hinweise; ~30 Fenster',
    sprites: '41 TGA in Media/ (Beute-Glitzer, Balken, Icon)',
    scores: [3, 3, 2, 3, 3, null, 3, 3],
    files: ['UI/Options/*.lua (eine Datei je Reiter)', 'UI/Options/Window.lua (Fuß, Öffnen)', 'UI/LootSparkle*.lua (BLEND+ADD-Schichten)', 'UI/LFGOwnGroupTab.lua:87,254,267', 'Assist/ThreatDisplay.lua:60,128', 'Assist/Mail.lua:200'],
    swaps: [
      ['12 Reiter in einer Zeile (inkl. Klassen-Addon)', 'Addon-Wahl im Kopf + Seitenleiste je Addon'],
      ['65 Controls in 17 Abschnitten auf „Oberfläche“ bei „Alle Optionen“', 'max. 7 Basis-Controls je Abschnitt, Rest „Erweitert (n)“ pro Abschnitt'],
      ['7 Knöpfe „Vorschau: …“ (Level-Up, Einblendung, Glitzern …)', 'dauerhafte Seitenvorschau 200 px wie bei Cooldown Time'],
      ['Offsets an Blizzard-Rahmen (LFG 21/16, Drohung -30/-22, Post -60/-30) ohne Herkunftskommentar', 'grid-ok-Kommentar mit Quelle (Blizzard-Vorlage) oder Token'],
    ],
  },
  {
    id: 'LevelTimer_Core', name: 'Level Time Core', toc: 'LevelTimer_Core/LevelTimer_Core.toc', folder: 'LevelTimer_Core/',
    framework: 'Define/Embed-Bibliothek: Theme, Widgets, OptionsBuilder (2.026 Zeilen), TabStrip, Dropdown, TableView', lua: 26,
    menus: 'stellt die Shell aller Einstellungsfenster', sprites: 'keine',
    scores: [4, 3, 3, 3, null, null, null, 4],
    files: ['LevelTimer_Core/Lib/Theme.lua:32 (Theme.SPACE xs=2, xxl=20)', 'LevelTimer_Core/Lib/Widgets.lua:84-94 (Tokens)', 'LevelTimer_Core/Lib/OptionsBuilder.lua:133-140 (Einklappen +/−, Geändert-Symbol je Control)', 'LevelTimer_Core/Lib/OptionsBuilder.lua:1474-1495 (Spaltenbreite gemessen)', 'LevelTimer_Core/Lib/Widgets.lua:604 (Offset 6)'],
    swaps: [
      ['Zwei Abstandsskalen (Theme.SPACE mit 2/20, Widgets 4..16)', 'eine Token-Datei Lib/Tokens.lua, Theme/Widgets lesen daraus'],
      ['Kein PixelUtil (0 Treffer)', 'Widgets.Hairline über PixelUtil (in Forever vorhanden)'],
      ['„Alle Optionen“ schaltet advanced nur global; Einklappen (+/−) gibt es schon', 'advanced je Abschnitt unter „Erweitert (n)“ mit dem vorhandenen Einklappen'],
    ],
  },
  {
    id: 'BattleTime', name: 'Battle Time', toc: 'BattleTime/BattleTime.toc', folder: 'BattleTime/',
    framework: 'gehostet von Level Time (ns.HOSTED) oder Kern eingebettet', lua: 35,
    menus: '1 Reiter mit 31 Controls in 4 Abschnitten auf einer Seite (27 Checkboxen); 17 UI-Dateien (Übersicht, Verlauf, Karten-HUD, Warteschlange, Balken)',
    sprites: '1 TGA (Icon)',
    scores: [3, 2, 2, 2, 2, null, 3, 3],
    files: ['BattleTime/UI/BattlegroundOverview.lua:39-73 (ROW_HEIGHT 18, CLASS_GAP 6, RANK_GAP 6)', 'BattleTime/UI/BattlegroundHistoryWindow.lua:19 (TILE_HEIGHT 54)', 'BattleTime/UI/BattlegroundMapTimers.lua:13-14 (BAR_HEIGHT 14, OFFSET_X 14)', 'UI/Options/Battleground.lua'],
    swaps: [
      ['31 Controls (4 Abschnitte) auf einer einzigen Seite', 'Seiten: Übersicht, Karte, Ansagen, Verlauf'],
      ['„Vorschau mit Beispieldaten“-Knopf', 'Seitenvorschau mit Beispieldaten, immer sichtbar'],
      ['Dauertext „· Mausrad“ in der Fußzeile', '„?“-Tooltip am Kopf (DESIGN.md: Erklärtexte nie dauerhaft)'],
      ['Abstände 6 / 14 / 54', 'Dichte-Ausnahme mit 4 / 8 / 16 aus DESIGN.md'],
    ],
  },
  {
    id: 'CooldownTime_Core', name: 'Cooldown Time Core', toc: 'CooldownTime_Core/CooldownTime_Core.toc', folder: 'CooldownTime_Core/',
    framework: 'CooldownTimeCore Define/Embed, nutzt ns.Widgets/ns.OptionsBuilder des Level-Time-Kerns', lua: 29,
    menus: '5 Seiten (Alerts, Alert-Editor, Cooldowns, Auren, Sounds) + feste Seitenvorschau 200 px',
    sprites: '2.200 TGA: 10 Arten × 5 Stile × 8 Formen × Stufe 1–5 + Max',
    scores: [2, 3, 3, 4, 2, 2, 2, 3],
    files: ['CooldownTime_Core/UI/AuraSprites.lua:55 (jede Textur ADD)', 'CooldownTime_Core/Assist/StackAuras.lua:93-101 (Stufen + Max-Bild)', 'CooldownTime_Core/UI/AlertEffects.lua:14-16 (Puls 3 × 1,8 s)', 'CooldownTime_Core/UI/StackAuraPreview.lua:19-20 (BACKDROP, local GAP)', 'CooldownTime_Core/UI/AuraStyleData.lua (Lagen, generiert)', 'tools/artwork/aura_styles_lunar.go:34-54', 'tools/artwork/aura_styles_nature.go:53-58'],
    swaps: [
      ['Formen Ring/Kapsel/Bogen/Seiten aus Glow-Strichen', 'Motiv-Formen: Astrolabium mit Mondphasen, wachsende Ranke, Sturmkrone'],
      ['Nur ADD: auf Schnee/Heilig unsichtbar', 'Basis BLEND + Leuchten ADD (zwei Texturen je Stufe)'],
      ['Max-Bild bringt je nach Stil nur +4 % bis +103 % Licht über Stufe 5; Puls endet nach 3 Durchgängen', 'Max ≥ +40 % Licht plus neue Form; Puls, solange Max gilt (abschaltbar)'],
      ['Monde mit Linien-Schraffur, Radius 8–14 px', 'Terminator-Kurve, Krater, Radius ≥ 16 px'],
    ],
  },
  {
    id: 'CooldownTime', name: 'Cooldown Time', toc: 'CooldownTime/CooldownTime.toc', folder: 'CooldownTime/',
    framework: 'nur Daten (Data/ClassSets.lua) + Core.lua, 167 Zeilen', lua: 2,
    menus: 'keine eigene Oberfläche (Seiten kommen aus CooldownTime_Core)', sprites: '1 TGA (Icon)',
    scores: null,
    files: ['CooldownTime/Data/ClassSets.lua:72,90 (DRUID-Zauber, Classic-IDs)', 'CooldownTime/Media/Icon.tga (NO_BLEED)'],
    swaps: [['Icon ohne Color Bleeding', 'Icon durch build_sprites.py (Dilation)']],
  },
  {
    id: 'ShamanTimeForever', name: 'Shaman Time Forever', toc: 'ShamanTimeForever/ShamanTimeForever.toc', folder: 'ShamanTimeForever/',
    framework: 'CooldownTimeCore.ClaimClass (Forever), 134 Zeilen', lua: 2,
    menus: 'eigener Top-Reiter neben „Cooldown Time“', sprites: 'keine eigenen (Blitz-Auren aus dem Core)',
    scores: [3, null, 2, 4, 3, 3, 3, 3],
    files: ['ShamanTimeForever/Core/*.lua', 'ShamanTimeForever/Data/*.lua', 'curseforge/shamantimeforever/images/*.jpg (Ingame-Belege)'],
    swaps: [
      ['Eigener Reiter „Shaman Time Forever“', 'Seite „Schamane“ unter Cooldown Time'],
      ['6 Orts-Checkboxen je Stapel-Aura', 'eine Auswahl „Wo zeigen“ (Überall / Instanzen / eigene)'],
    ],
  },
  {
    id: 'StreamGoal', name: 'Stream Goal', toc: 'StreamGoal/StreamGoal.toc', folder: 'StreamGoal/',
    framework: 'OptionsBuilder (Options.lua) + eigenes Fenster (Window/: Goals, Bingo, Wheel, History, Collection)', lua: 50,
    menus: '3 Unterseiten (Karten, Bingo, Glücksrad) + Fenster mit 5 Seiten', sprites: '5 TGA (Glücksrad, Icon)',
    scores: [3, 2, 3, 2, 3, null, null, 3],
    files: ['StreamGoal/Window/BingoPage.lua:22-30 (-26, 14, 3, 10)', 'StreamGoal/BingoView.lua:19-24 (CELL_GAP 3, TITLE_HEIGHT 18)', 'StreamGoal/Tracker.lua:23 (CARD_GAP 6)', 'StreamGoal/Wheel.lua:81 (-6)', 'StreamGoal/Options.lua:113-117 (Vorschau-Knopf)', 'StreamGoal/Window/Manager.lua:21-28 (Fenster 960, PAGE_TOP -76, FOOTER_HEIGHT 34)'],
    swaps: [
      ['3 Vorschau-Knöpfe (Karten, Bingo, Rad)', 'Seitenvorschau der Shell'],
      ['Erledigt = grüne Vollfläche, Farbe allein', 'Status-Token + Haken-Symbol'],
      ['Zellabstand 3, Titelhöhe 18', 'GROUP_GAP 8 / LINE_GAP 4, Kopf 40'],
      ['Fenster 960 breit, Fuß 34 hoch', 'Fenster „Groß“ 1000 × 680, Fuß aus ROW_COMPACT + Padding'],
    ],
  },
  {
    id: 'LevelTimer_Archive', name: 'Level Time Archive', toc: 'LevelTimer_Archive/LevelTimer_Archive.toc', folder: 'LevelTimer_Archive/',
    framework: 'Load-on-Demand-Datenablage (3 Zeilen Lua)', lua: 1, menus: 'keine', sprites: 'keine', scores: null,
    files: ['Tracking/JournalArchive.lua (Nutzer)'], swaps: [],
  },
  {
    id: 'LevelTimer_DataExtractor', name: 'Data Extractor (lokal)', toc: 'LevelTimer_DataExtractor/LevelTimer_DataExtractor.toc', folder: 'LevelTimer_DataExtractor/',
    framework: 'Entwicklerwerkzeug (/lte, /lt debug), nie veröffentlicht (.pkgmeta ignore)', lua: 33,
    menus: 'Prüf-Liste /lte todo (Widgets.CreatePanel/CreateWindowHeader, Blizzard-InputBoxTemplate) und Hinweisfenster', sprites: 'keine',
    scores: [3, 3, 3, null, null, null, null, 3],
    files: ['LevelTimer_DataExtractor/Debug/CheckList.lua:30-34 (HEADER 44, LINE 14)', 'LevelTimer_DataExtractor/Debug/CheckList.lua:137 (InputBoxTemplate)', 'LevelTimer_DataExtractor/Debug/CheckReminders.lua:18-23 (Tokens eingehalten)'],
    swaps: [['Kopf 44 statt HEADER_HEIGHT 40, Blizzard-Eingabefeld', 'Widgets.CreateWindowHeader-Höhe, gemeinsames Eingabefeld']],
  },
];

// Hotspots auf Screenshots: x/y in % des Bilds
window.SHOT_PINS = {
  'settings-auras': [
    { x: 50, y: 2.5, tag: 'ÜBERLADEN', text: '12 Reiter in einer Zeile; „Shaman Time Forever“ und „Cooldown Time“ sind Geschwister, 2 Reiter ohne Symbol.', file: 'UI/Options/Window.lua, ShamanTimeForever/' },
    { x: 25, y: 70, tag: 'SPACING', text: 'Dropdown-Kanten bei x = 344 / 331 / 393 px: jede Auswahl hängt an der Breite ihres Labels.', file: 'CooldownTime_Core/UI/OptionsPages.lua:411-452' },
    { x: 90, y: 45, tag: 'SPACING', text: 'Vorschau: Aura 170 px breit, „Stacks: 5/5“ 190 px darunter; Spalte zu ~60 % leer, nur dunkler Grund.', file: 'CooldownTime_Core/UI/StackAuraPreview.lua:13-20' },
    { x: 87, y: 95, tag: 'INKONSISTENT', text: 'Level-Time-Aktionen „Edit layout“ / „Session summary“ im Fuß einer Cooldown-Seite.', file: 'UI/Options/Window.lua' },
    { x: 31, y: 84, tag: 'ÜBERLADEN', text: '6 Orts-Checkboxen je Stapel-Aura statt einer Auswahl.', file: 'CooldownTime_Core/UI/ConditionOptions.lua' },
    { x: 92, y: 14, tag: 'STACK-UX', text: 'Aura-Leiste: weiße Zahl auf Icon = Blizzard-Standard ohne eigenen Mehrwert.', file: 'CooldownTime_Core/Assist/AuraBar.lua' },
  ],
  'maelstrom-5-stacks': [
    { x: 47, y: 57, tag: 'SPRITE-SCHWACH', text: 'Ring aus Blitz-Strichen: stark auf dunklem Boden, aber reine ADD-Textur – auf Schnee/Heilig fast unsichtbar.', file: 'CooldownTime_Core/UI/AuraSprites.lua:55' },
    { x: 60, y: 40, tag: 'STACK-UX', text: 'Max-Puls läuft 3 Durchgänge (≈ 5 s), danach ruhig; der Unterschied zu Stufe 5 hängt dann am Max-Bild (je nach Stil +4 % bis +103 % Licht).', file: 'CooldownTime_Core/UI/AlertEffects.lua:14-16, Assist/StackAuras.lua:97-99' },
    { x: 55, y: 11, tag: 'INKONSISTENT', text: 'Aura-Icon mit Goldrahmen + Zahl, Cooldown-Icon unten mit anderem Rahmen: zwei Icon-Stile.', file: 'CooldownTime_Core/Assist/AuraBar.lua, CooldownBar.lua' },
  ],
  'score': [
    { x: 30, y: 24, tag: 'SPACING', text: 'Klassenzeilen: Icon 14 px, CLASS_GAP 6, RANK_GAP 6 – außerhalb des Rasters (Dichte-Ausnahme erlaubt 4).', file: 'BattleTime/UI/BattlegroundOverview.lua:56-73' },
    { x: 15, y: 83, tag: 'ALTBACKEN', text: 'Dauertext „Plätze 1-13 von 79 · Mausrad“: Bedienhinweis gehört in den „?“-Tooltip.', file: 'BattleTime/UI/BattlegroundOverview.lua' },
    { x: 79, y: 40, tag: 'INKONSISTENT', text: 'Ziel-Balken mit eigenem Stil, nicht die drei Balkenhöhen 6/12/24 bzw. 16 im Overlay.', file: 'BattleTime/UI/BattlegroundOverview.lua' },
  ],
  'goal-bingo': [
    { x: 50, y: 50, tag: 'SPACING', text: 'Zellabstand 3 px, Text-Inset 3 px.', file: 'StreamGoal/BingoView.lua:19, Window/BingoPage.lua:26-27' },
    { x: 18, y: 5, tag: 'SPACING', text: 'Titelhöhe 18 statt Kopf 40 bzw. Abschnittskopf 16.', file: 'StreamGoal/BingoView.lua:21' },
    { x: 52, y: 23, tag: 'INKONSISTENT', text: 'Erledigt = grüne Vollfläche ohne Symbol: Farbe trägt den Status allein (DESIGN.md „Farbe nie allein“).', file: 'StreamGoal/BingoView.lua' },
  ],
};

// Seiten für Cooldown Time: Seiten-, Abschnitts- und Control-Namen aus CooldownTime_Core/UI/OptionsPages.lua:169-471
// + CooldownTime_Core/Locales/deDE.lua; Aura-Leiste/Stapel-Auren zusätzlich wie im Screenshot settings-auras.png.
// Tooltips gekürzt; advanced-Markierung (4. Feld) nur, wo die Quelle sie setzt bzw. als Vorschlag (Feld 6 = true).
window.CT_PAGES = [
  { label: 'Alarme', subs: [
    { label: 'Darstellung', items: [['check', 'Zauber auf der Aktionsleiste leuchten lassen', 'Lässt bereite Zauber auf der Aktionsleiste leuchten.', 0, 1], ['slider', 'Symbolgröße', 'Größe der Alarm-Symbole.', 0, 0]] },
    { label: 'Allgemein', items: [['select', 'Sprache', 'Sprache von Cooldown Time.', 1, 0], ['check', 'Minimap-Knopf zeigen', 'Knopf an der Minimap.', 0, 1]] },
  ] },
  { label: 'Alarm-Editor', subs: [{ label: 'Alarm-Editor', items: [['special', 'Liste der Alarme mit Bedingungen', 'Eigene Alarme anlegen und bearbeiten.', 0, 0]] }] },
  { label: 'Abklingzeiten', subs: [
    { label: 'Abklingzeit-Leiste', items: [['slider', 'Symbolgröße', '24 / 32 / 40 px.', 0, 0], ['slider', 'Abstand', 'Abstand zwischen den Symbolen.', 1, 0], ['select', 'Wachstumsrichtung', 'Rechts, links, oben, unten.', 1, 0], ['select', 'Zauber auf der Leiste', 'Vorauswahl der Zauber.', 0, 0]] },
    { label: 'Zauber der Klasse', items: [['check', 'Zauber zusammenfassen', 'Mehrere Ränge/Zauber in einem Symbol.', 1, 0], ['select', 'Zusammenfassen mit', 'Gruppe wählen.', 1, 0], ['button', 'Gruppe auflösen', 'Trennt die Gruppe wieder.', 1, 0], ['button', 'Eintrag entfernen', 'Entfernt den Zauber von der Leiste.', 1, 0]] },
  ] },
  { label: 'Auren', subs: [
    { label: 'Aura-Leiste', items: [['check', 'Eigene Buffs zeigen', 'Zeigt eigene Buffs in der Aura-Leiste.', 0, 1], ['check', 'Eigene Debuffs am Ziel zeigen', 'Zeigt deine Schadensauren (DoTs) und Schwächungen auf dem Ziel.', 0, 1], ['check', 'Fehlende Buffs abgedunkelt zeigen', 'Abgedunkelter Platzhalter für fehlende Selbst-Buffs.', 1, 0], ['slider', 'Symbolgröße', 'Größe der Symbole in px.', 0, 0], ['slider', 'Abstand', 'Abstand der Symbole.', 1, 0], ['select', 'Wachstumsrichtung', 'Rechts, links, oben, unten.', 1, 0]] },
    { label: 'Stapel-Auren', items: [['check', 'Stapel-Auren zeigen', 'Großes Stapel-Bild um die Figur.', 0, 1], ['select', 'Schadensart', 'Farbe und Motiv der Aura.', 0, 0], ['select', 'Stil', 'Motiv innerhalb der Schadensart.', 0, 0], ['select', 'Anordnung', 'Kreis, Kapsel, Bogen oben, Seiten.', 0, 0], ['select', 'Wo zeigen', 'Ersetzt die 6 Orts-Checkboxen (Kampf, Gruppe, Schlachtzug, Dungeon, Schlachtfeld, Arena).', 0, 0, true], ['check', 'Max dauerhaft pulsieren', 'Max pulsiert, solange die Stapel voll sind.', 1, 1, true]] },
  ] },
  { label: 'Töne', subs: [
    { label: 'Aura-Töne', items: [['select', 'Lautstärke-Kanal', 'Über welchen Kanal die Töne laufen.', 1, 0]] },
    { label: 'Töne je Aura', items: [['select', 'Aura', 'Ton je Aura wählen.', 0, 0]] },
  ] },
  { label: 'Schamane', subs: [{ label: 'Waffe des Mahlstroms: 5 Stapel (Shaman Time Forever)', items: [['select', 'Schadensart', 'Blitz', 0, 0], ['select', 'Stil', 'Sturmband', 0, 0], ['select', 'Anordnung', 'Bogen oben', 0, 0], ['select', 'Wo zeigen', 'Ersetzt die 6 Orts-Checkboxen.', 0, 0, true]] }] },
];

// Stream Goal: echte Labels aus StreamGoal/Options.lua + StreamGoal/Locales/deDE.lua
window.SG_PAGES = [
  { label: 'Ziel-Karten', subs: [
    { label: 'Darstellung', items: [['check', 'Ziel-Karten anzeigen', 'Zeigt die Ziel-Karten am Bildschirm.', 0, 1], ['slider', 'Karten höchstens', 'So viele Karten gleichzeitig.', 0, 0], ['select', 'Kartenfarbe', 'Farbe der Karten.', 1, 0]] },
    { label: 'Größe und Position', items: [['slider', 'Größe', 'Größe der Karten.', 0, 0], ['button', 'Layout bearbeiten', 'Karten mit der Maus verschieben.', 0, 0], ['button', 'Zurücksetzen', 'Position zurücksetzen.', 1, 0], ['button', 'Vorschau', 'Zeigt kurz Beispielkarten.', 0, 0]] },
    { label: 'Minimap', items: [['check', 'Minimap-Button anzeigen', 'Knopf an der Minimap.', 0, 1]] },
  ] },
  { label: 'Bingo', subs: [{ label: 'Bingo-Schein', items: [['check', 'Bingo-Schein zeigen', 'Zeigt den Bingo-Schein.', 0, 1], ['check', 'BINGO in den Gruppenchat', 'Meldet BINGO im Gruppenchat.', 1, 0], ['button', 'Schein füllen', 'Öffnet den Bingo-Editor.', 0, 0], ['button', 'Vorschau', 'Zeigt kurz einen Beispiel-Schein.', 0, 0]] }] },
  { label: 'Glücksrad', subs: [{ label: 'Glücksrad', items: [['check', 'Rad drehen lassen', 'Animation beim Drehen.', 0, 1], ['check', 'Klicken beim Drehen', 'Klick-Ton bei jedem Feld.', 1, 1], ['check', 'Bei jedem Level-Up drehen', 'Dreht automatisch beim Level-Up.', 0, 0], ['slider', 'Neuwürfe je Drehung', 'Wie oft neu gewürfelt werden darf.', 1, 0], ['slider', 'Ergebnis zeigen', 'Wie lange das Ergebnis stehen bleibt.', 1, 0], ['button', 'Vorschau', 'Zeigt kurz das Rad.', 0, 0], ['button', 'Glücksrad drehen', 'Dreht das Rad jetzt.', 0, 0]] }] },
];

window.TOKENS = [
  ['Abstände', 'LINE_GAP 4 · GROUP_GAP 8 · CARD_PADDING 12 · SECTION_GAP 16 · Fenster 16 × 12'],
  ['Höhen', 'ROW_COMPACT 28 · ROW_LIST 32 · HEADER_HEIGHT 40 · Seitenvorschau 200'],
  ['Farben', 'Gold #ffd100 · Panel #08080a · Rahmen #555 · Trenner #333 · Auswahl #3a2e0c'],
  ['Schrift', 'min. 12 · Standard 13 · Titel 16/700'],
  ['Sprites', '2er-Potenzen ≤ 1024 · Dilation · Gutter 2 px · BLEND-Basis + ADD-Leuchten'],
  ['BLP', '≥ 48 Alpha-Stufen (weicher Verlauf) = unkomprimiert · sonst DXT5 erlaubt'],
];
