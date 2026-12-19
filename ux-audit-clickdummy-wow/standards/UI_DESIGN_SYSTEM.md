# UI-Designsystem der Level-Time-Suite

**Grundlage:** `docs/clickdummy/DESIGN.md` bleibt die Quelle für Tokens, Abstände, Schrift und Fenstergrößen. Dieses Dokument ergänzt nur, was dort fehlt (Suite-Shell, Progressive Disclosure, Pixel-Präzision, Teilen über Addons). Widerspricht etwas DESIGN.md, gilt DESIGN.md, und der Widerspruch ist ein Fehler in diesem Dokument.

## 1. Tokens (Lua-Quelle der Wahrheit)

| Bereich | Lua | Werte |
|---|---|---|
| Abstände | `Widgets.LINE_GAP`, `GROUP_GAP`, `CARD_PADDING`/`ICON_TEXT_GAP`, `SECTION_GAP`, `WINDOW_PAD_X/Y` | 4 / 8 / 12 / 16, Fenster 16 x 12 |
| Höhen | `Widgets.ROW_COMPACT`, `ROW_LIST`, `HEADER_HEIGHT` | 28 / 32 / 40 |
| Farben Bedienfenster | `Theme.NEUTRAL` | Panel `#08080a`, Rahmen `#555`, Knopf `#1d1d1d` |
| Farben HUD | `Theme.COLORS` über Presets (`classic`, `flat`, `minimal`, `colorblind`) | |
| Schrift | `Theme`-Fonts, Minimum 12 | Titel 16/700, Standard 13 |

Offene Drift, die vor neuen Tokens zu beheben ist:

- `Theme.SPACE = { xs = 2, ..., xxl = 20 }` (`LevelTimer_Core/Lib/Theme.lua:32`) enthält 2 und 20, die DESIGN.md nicht kennt; `xs`/`xxl` werden nirgends benutzt. Entfernen oder auf `Widgets`-Konstanten zurückführen: **eine** Abstandsskala.
- Lokale Abstands-Konstanten außerhalb der Skala: `StreamGoal/Window/BingoPage.lua:22-30` (`SIZE_TABS_TOP = -26`, `TAB_GAP = 14`, `CELL_GAP = 3`, `CONTROLS_GAP = 10`), `StreamGoal/Tracker.lua:23` (`CARD_GAP = 6`), `BattleTime/UI/BattlegroundOverview.lua:56,59` (`CLASS_GAP`, `RANK_GAP = 6`), `CooldownTime_Core/UI/StackAuraPreview.lua:20` (`local GAP = 8` statt `Widgets.GROUP_GAP`).
- Fenster- und Kopfmaße außerhalb der Tokens: `StreamGoal/Window/Manager.lua:22-28` (Fenster 960 statt 1000, `PAGE_TOP = -76`, `FOOTER_HEIGHT = 34`), `LevelTimer_DataExtractor/Debug/CheckList.lua:31` (`HEADER = 44` statt 40), `BattleTime/UI/BattlegroundMapTimers.lua:13` (`BAR_HEIGHT = 14`).
- Erlaubte, aber unkommentierte Ausnahmen: Offsets an Blizzard-Rahmen bzw. in Blizzard-Nachbildungen (DESIGN.md Tokens, letzter Punkt) wie `UI/LFGOwnGroupTab.lua:87,254,267`, `Assist/ThreatDisplay.lua:60,128`, `Assist/Mail.lua:200`, `UI/LFGSearchTab.lua:250,259`. Sie bleiben, bekommen aber einen Kommentar `grid-ok: <Blizzard-Vorlage>`. `BattleTime` `ROW_HEIGHT = 18` ist die dokumentierte Dichte-Ausnahme.

## 2. Regel gegen Magic Numbers

- `SetPoint`-Offsets sind `0`, ein `Widgets`-Token, ein Vielfaches davon oder eine benannte lokale Konstante mit Begründung (`-- 1 px: Rahmenlinie`).
- 1 bis 2 px sind nur für Rahmen, Haarlinien und optische Korrekturen von Schrift erlaubt.
- `luacheck` kann das nicht prüfen; der Quality Gate (`QUALITY_GATE_CHECKLIST.md`) enthält einen Grep.

## 3. Pixel-Präzision

- Hairlines und 1-px-Rahmen über `PixelUtil.SetHeight/SetWidth/SetPoint` (in WoW Forever vorhanden: `.cache/wow-ui-source/forever/Interface/AddOns/Blizzard_SharedXML/PixelUtil.lua`). Heute nutzt kein Addon der Suite `PixelUtil`; bei UI-Scale 0,64 werden 1-px-Linien dadurch 0 oder 2 px breit.
- Einführung über **einen** Helfer in `LevelTimer_Core/Lib/Widgets.lua` (z. B. `Widgets.Hairline(parent, edge)`), nicht verstreut.
- Test: UI-Scale 0,64 / 0,8 / 1,0 (QUALITY_GATE).

## 4. Suite-Shell (eine Einstellungs-Oberfläche für alle Addons)

Ist: `LevelTimer_Core/Lib/OptionsBuilder.lua` ist schon die gemeinsame Basis und kann mehr, als der Prompt dieses Audits annahm: Suche mit Hervorhebung, „Alle Optionen“, einklappbare Überschriften (+/−), Geändert-Symbol je Control mit festem Platz (`OptionsBuilder.lua:133-140`), Spaltenbreiten aus der längsten Beschriftung (`:1474-1495`), feste Seitenvorschau (`builder.SetSidePanel`). Cooldown Time, Battle Time und Stream Goal nutzen sie. Probleme: 12 Reiter in einer Zeile (Klassen-Addon bringt eigenen Reiter), Fußzeile mit Level-Time-Aktionen auch auf Cooldown-Seiten, Geändert-Status nur am Control (nicht an Seite/Reiter), advanced nur global, 11 Knöpfe „Vorschau …“ neben der festen Seitenvorschau.

Soll:

```
┌ Kopf 40: [Addon-Wahl ▾]  Titel (Gold 16/700)      [Suche……]  [☐ Alle Optionen]  [✕]
├ Seitenleiste 200: Seiten des gewählten Addons (Symbol 16 + Text)
│   • geänderte Seiten tragen einen Punkt (≠ Standard)
├ Inhalt (flex): Abschnitte; je Abschnitt max. 6–7 Basis-Controls,
│   Rest unter „Erweitert (n)“ einklappbar (Zähler = Anzahl, „· m geändert“)
├ Vorschau 200 (DESIGN.md Layout): live, mit Hintergrundwahl dunkel / hell / chaotisch
└ Fuß: nur Seitenaktionen (Seite zurücksetzen links, Primär rechts); Addon-Aktionen in den Kopf
```

- **Addon-Wahl statt Reiterflut:** Level Time, Cooldown Time, Battle Time, Stream Goal stehen in einer Auswahl im Kopf; ihre Seiten in der Seitenleiste. Klassen-Addons (Shaman Time Forever) bekommen **keinen** eigenen Reiter, sondern erscheinen als Seite unter Cooldown Time (sie beanspruchen dort schon die Klasse über `CooldownTimeCore.ClaimClass`).
- **Label-Spalte:** heute wird jede Auswahlzeile einzeln gemessen, daher springen die Dropdown-Kanten (Screenshot: x = 331 / 344 / 393 px). Soll: eine gemeinsame Kante je Abschnitt, Breite = längstes Label des Abschnitts in der aktuellen Sprache, mindestens 96.
- **Geändert-Markierung:** das vorhandene Symbol je Control bleibt; neu sind ein Punkt an Seite und Reiter sowie die Anzahl am Knopf „Seite zurücksetzen“.
- **Progressive Disclosure:** `advanced = true` (gibt es schon) wird pro Abschnitt unter „Erweitert (n)“ mit dem vorhandenen Einklappen gezeigt, statt nur global über „Alle Optionen“. Der globale Schalter bleibt für Profis.
- **Live-Vorschau statt Zahlen-Raten:** Position, Größe, Abstand werden in der Vorschau oder über „Layout bearbeiten“ gezogen; Slider zeigen die Wirkung sofort.

## 5. Standard-Controls

Nur die Elemente aus DESIGN.md „Wiederverwendbare Elemente“. Neue Controls entstehen in `LevelTimer_Core/Lib/` und werden über `LevelTimerCore.Embed` bzw. `CooldownTimeCore.Embed` geteilt; ein Addon-Ordner bekommt nie eine eigene Kopie eines Widgets.

## 6. Teilen über Addons (Architektur)

Ist: zwei Kern-Libs mit eigenem `Define/Embed` (`LevelTimer_Core`, `CooldownTime_Core`), CooldownTime_Core nutzt `ns.Widgets`/`ns.OptionsBuilder` aus dem eingebetteten Level-Time-Kern. Das ist richtig und bleibt.

Soll:

1. **Ein Token-Modul** `LevelTimer_Core/Lib/Tokens.lua` (über `Define`) mit Abständen, Höhen, Farben, Schriftgrößen und Sprite-Pfaden der Suite; `Widgets`/`Theme` lesen daraus. Kein Addon definiert eigene Abstands-Konstanten.
2. **Sprite-Manifest je Addon** (`SpriteManifest.lua`, erzeugt von `build_sprites.py`): Pfad, Größe, Raster, Blend-Modus. Lua liest Blend-Modus und FlipBook-Daten aus dem Manifest, nie hart codiert.
3. **Kein Copy-Paste-Sync:** Battle Time allein und Cooldown Time allein betten den Kern ein (schon so). Für Lokalisierung bleibt der bekannte Doppelpflege-Fall (BattleTime/Locales) dokumentiert in CLAUDE.md.
4. **Clickdummy-Spiegel:** jede Shell-Änderung zuerst in `docs/clickdummy/project/` (DESIGN.md Ablauf).
