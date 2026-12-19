# Design-Regeln Clickdummy und Addon-UI

Gilt für jeden neuen oder geänderten Screen im Clickdummy (`docs/clickdummy/project/`) und in der Addon-UI.

## Tokens

- Gold `#ffd100`: Titel, Reiter, Spaltenköpfe, Primär. Gold-Hover `#fff1a8`.
- Panel `rgba(8,8,10,0.95)`, auch für Tooltips. Rahmen `#555`, Trenner `#333`.
- Input-Hintergrund `#111`, Button-Hintergrund `#1d1d1d`, Auswahl-Hintergrund `#3a2e0c`.
- Text `#f2f2f2`, sekundär `#c8c8c8`, Notiz `#8a8a8a`, Label `#9fb3a8`.
- Keine neuen Grautöne und Rottöne. Nur die Tokens verwenden.
- Fenster, die ein Blizzard-Fenster ersetzen (z. B. die Gruppensuche), übernehmen Blizzards Look und Vorlagen (Porträtrahmen, rote Knöpfe, Blizzard-Auswahllisten, dessen Atlanten) statt der Addon-Tokens.

## Abstände & Größen

- Abstände nur 4 / 8 / 12 / 16 / 24.
- Im Code nur über die Konstanten in `LevelTimer_Core/Lib/Widgets.lua` (`WINDOW_PAD_X/Y`, `HEADER_HEIGHT`, `CARD_PADDING`, `ICON_TEXT_GAP`, `LINE_GAP`, `GROUP_GAP`, `SECTION_GAP`, `ROW_COMPACT`, `ROW_LIST`).
- Fenster-Padding 12 x 16, Kopfhöhe 40.
- Karten-Padding 12 (rundum), Abstand Symbol zu Text 12, Zeilenabstand 4, Balken 8 unter dem Text. Gap in einer Gruppe 8, zwischen Gruppen 16.
- Radius 6 für Fenster und Panels, 4 für Controls.
- Controls 28 (kompakt) oder 32 (Standard). Listenzeile 32. Close-Button 24 x 24.

## Schrift

- Minimum 12, Standard 13.
- Fenstertitel 16 / 700. Hero-Zahl 20 / 700. Größe 26 nur im Level-up-Popup.
- Gewicht 600 nur für Labels und Spaltenköpfe, 700 für Titel.
- Zahlen tabellarisch (tabular), in Tabellen rechtsbündig.
- Mockups nutzen Inter, das Spiel FRIZQT / ARIALN. Textbreiten im Spiel prüfen.

## Fenster

- Klein 340 breit (Anzeigen, Karten). Tooltips maximal 420 breit.
- Mittel 640 x 520. Groß 1000 x 680.
- Ausnahmen: Dungeon Guide 440 x 520 (Seitenfenster neben dem Spielgeschehen, Porträt plus Text; 640 verdeckt zu viel), Gruppensuche 480 x 680 (folgt Blizzards Gruppensuche).
- Maximal ca. 60 % der Bildschirmbreite bei 1080p. Lesbar bei UI-Scale 0.64.
- Maximal 2 Spalten. Eine dritte Spalte wird zum Einblend-Detail.
- Fensterkopf: Titel links in Gold, Aktionen rechts, Close ganz rechts, Trenner `#333`.
- Jedes Fenster ist verschiebbar und mit Esc schließbar.

## Layout

- Liste links (oder oben), Detail rechts (oder unten).
- Filter oben als Chips oder Dropdowns. Seltene Filter in "Weitere Filter (n aktiv)" einklappen.
- Maximal 2 Reiter-Ebenen, bevorzugt eine.
- Ein Primärbutton pro Fenster (goldener Rand), rechts unten.
- Cooldown Time: Jede Einstellungsseite mit sichtbarer Wirkung hat eine feste Vorschau rechts (Seitenfeld, 200 px breit, `builder.SetSidePanel`; eins je Seite). Sie zeigt die Auswahl sofort und läuft unabhängig von Kampf, gelernten Zaubern und dem Schalter "Aktiv" (aus = blass). Zustände wie Stapel spielt sie als Animation ab. Keine Knöpfe "Vorschau", die nur ein paar Sekunden am Bildschirm zeigen.

## Ausnahme: dichte Overlays im Kampf

Gilt nur für Anzeigen, die während des Spiels dauerhaft im Blick stehen (Schlachtfeld-Fenster, Rangliste von Battle Time). Sie bleiben klein und dicht, damit sie die Sicht nicht verdecken:

- Fenster-Padding 8 statt 12 x 16, Gap zwischen Gruppen 4, Fensterbreite 240 (Schlachtfeld-Fenster) bzw. nach Inhalt, Deckkraft 0,8.
- Balken 16 hoch (Text im Balken) statt der drei Fortschrittshöhen; Zeilen der Rangliste 18 statt 32.
- Keine Controls (28/32): bedient wird per Klick auf Balken und Kopf sowie Rechtsklick-Schnellmenü.
- Alles andere gilt unverändert: Tokens, Schrift ab 12, Tooltips, Texte ohne feste Breite. Fenster zum Bedienen (Einstellungen, Verlauf, Detailansicht) folgen den normalen Regeln.

## Tooltip vs. Detail

- Tooltip: 1 bis 3 Zeilen Zusatz, Begriffserklärung, Randfälle.
- Detailpanel: Vergleichbares, Anklickbares, mehr als 4 Zeilen, Aktionen.
- Erklärtexte nie dauerhaft im Fenster. Stattdessen ein "?"-Tooltip.

## Notizen

- Graue Notizen: `#8a8a8a`, 12 px, maximal eine Zeile, keine Handlungsanweisungen.
- Wichtige Hinweise nie grau.

## Farbe & Status

- Farbe nie allein: Ampel und Rot immer mit Symbol oder Text.
- Farbe nur für Abweichung oder Status. Normwerte neutral.
- Klassenfarbe nur für Spielernamen.
- Status: grün `#40ff40`, rot `#ff5050`, orange `#ff9a3c`, blau `#5fa8ff`.
- Laufzeit-Abweichung (`Lib/RunDelta.lua`, Dungeon-Fenster): blau mit Pfeil = schneller, orange mit Pfeil = langsamer (kein Grün/Rot, damit Farbsehschwäche passt).

## Lokalisierung

- Keine festen Textbreiten: `min-width` plus flex, bei Überlauf Ellipsis mit Tooltip.
- Für fr/es +30 % Textlänge einplanen. Buttons wachsen mit dem Text.
- Kein Text in Bildern.
- Labels maximal 2 Wörter.
- Jede Steuerung hat einen Tooltip in allen 4 Sprachen.

## Dichte

- Maximal 6 bis 7 Kernwerte je Ansicht sichtbar. Der Rest ist einklappbar oder im Tooltip.
- Listen: 5 bis 6 Standardspalten, weitere Spalten wählbar.
- Zeilenhöhe 32. Hover und Auswahl sind sichtbar.
- Einstellungen: Zeile 28 (Schalter, Navigation), Abschnittskopf 32, Seitenkopf 56, Navigation 232 breit. HUD-Symbole: Kern 40, Nebenzeile 32 (Kompakt 32/24); Hauptfenster-Tabelle: Zeile 20, Gruppenkopf 16 mit Trennlinie.
- Kommentare einzeilig, ellipsiert.

## Ablauf

- Neue Screens zuerst im Clickdummy mit diesen Tokens, dann im Code.
- Abweichungen im Clickdummy gelten als Fehler.
- Einstellungen und Verlauf lesen ihre Reiter, Steuerelemente und Spalten aus `project/options-data.json` und `project/history-data.json`. Nach Änderungen an `UI/Options/*.lua` oder den Verlaufstabellen neu erzeugen (aus dem Repo-Hauptordner): `python docs/clickdummy/gen/options.py . docs/clickdummy/project/options-data.json` und `python docs/clickdummy/gen/history.py . docs/clickdummy/project/history-data.json`.

## Wiederverwendbare Elemente

Vorhanden, nutzen statt neu bauen:

- Fensterrahmen: `Widgets.CreatePanel` / `Theme.ApplyPanel`
- Close: `Widgets.CreateCloseButton`
- Reiter: `Widgets.CreateTab`, `LevelTimer_Core/Lib/TabStrip.lua`
- Button: `Widgets.CreateButton`, Primärbutton `button:SetPrimary(true)`
- Hilfe "?": `Widgets.CreateHelpIcon`, `header:SetHelp(title, text)`
- Abschnittskopf: `Widgets.CreateSectionHeader` (Einstellungen: ohne Trennlinie, einklappbar mit Plus/Minus rechts im Kopf, nie ein führendes "-"/"+"; sonst Gruppenkopf mit Trennlinie)
- Geändert-Punkt in der Navigation: rund (6 px, Gold), am rechten Rand des Eintrags (`V2.ROUND_MASK`)
- Schalter (Einstellungen) / Checkbox / Slider: `Widgets.CreateSwitch` / `Widgets.CreateCheckbox` / `Widgets.CreateSlider`, `OptionsBuilder` (Navigation links mit Gruppen, Abschnitte als Karten, Seitenkopf mit "Seite zurücksetzen")
- Dropdown: `LevelTimer_Core/Lib/Dropdown.lua`
- Tabelle: `LevelTimer_Core/Lib/TableView.lua`
- Scroll: `Widgets.CreateScrollArea`
- Karten: `Lib/Card.lua`
- Tooltip: `Widgets.AttachTooltip`, `Lib/QuestTooltip.lua`
- Klassenfarbe: `Theme.ClassColor`
- Balken: `Theme.SetBarTexture`
- Formate: `Format.*`
- Diagramme: `Lib/Charts.lua`
- Rollen: `Lib/GroupRole.lua`

Neu zu extrahieren (noch nicht vorhanden):

- WindowHeader (Titel, Aktionen, Close)
- Chip (an / aus)
- Listenzeile mit Hover und Auswahl
- Label-Wert-Zeile
- Badge / Statuspunkt
- Notiz-Schriftrolle "note"
- Tooltip-Abschnittskopf "Level Time"
- Fortschrittsbalken in 3 Höhen (6 / 12 / 24)

## Icons

- Größen 16 (Zeile, Reiter), 20 (Fensterkopf), 24 (Schrittkopf im Assistenten), 32 (Symbole in HUD-Leisten, z. B. Cooldown Time; dort Kern 40 und Nebenzeile 32, Kompakt 32/24). Keine weiteren Zwischengrößen.
- Client-Symbole zuerst: `Interface\Icons\*` oder Atlas, die in Forever, Era und Retail existieren (Nachweis: Nutzung im Blizzard-UI-Code unter `.cache/wow-ui-source`). Eigene Grafiken nur, wenn der Client nichts Passendes hat.
- Setzen nur über `Widgets.SetIcon(texture, quelle, größe)` / `header:SetIcon(quelle)`. Fehlt ein Atlas im Client, bleibt das Icon weg und das Layout rutscht nach (Fallback ohne Icon).
- Ein Icon steht nie allein: immer neben Text oder mit Tooltip. Keine Farbe als Bedeutungsträger über das Icon.
- Im Clickdummy stehen Emojis als Platzhalter für das Client-Icon (gleiche Größe, Rahmen `#555`).
- Verwendet: Einrichtungsassistent (je Schritt und Kopf), Routen-Checkliste, Dungeonquest-Hinweis, Dungeon Guide, Verlauf, Lauf-Fenster, Rückblick und Hinweisfenster (Fensterkopf). Die Pfade stehen alle schon in `UI/Options/Icons.lua`; neue Symbole dort zuerst im Blizzard-Code nachweisen.
