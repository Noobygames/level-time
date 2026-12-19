# Quality Gate (Definition of Done vor Merge/Release)

Jeder Punkt ist ja/nein. Ein „nein“ blockiert den Merge.

## Automatisch

- [ ] `make test`, `make lint` (0 Warnungen), `make vet` grün.
- [ ] `make sprites-check` grün (Selbsttest + `validate --strict` aller Texturen, läuft auch in `make test`; Pipeline in `tools/sprites/`, Baseline `tools/sprites/reports/baseline.json` ist leer).
- [ ] Raster-Prüfung ohne Treffer in geänderten Dateien:
  `git diff --name-only main -- '*.lua' | python tools/gridlint/grid_lint.py -` (alle Dateien: `make gridlint`)
  (Treffer = Token oder benannte Konstante verwenden; begründete Ausnahme mit Kommentar `grid-ok: <Grund>`.)
- [ ] `npx impeccable detect <geänderter Clickdummy-Screen>` ohne Befund der Kategorie „slop“.

## Clickdummy-Spiegel

- [ ] Jeder geänderte Screen ist in `docs/clickdummy/project/` aktualisiert und neu veröffentlicht (DESIGN.md Ablauf).
- [ ] Optionen/Verlauf: `options-data.json` / `history-data.json` neu erzeugt.

## Suite-Konsistenz

- [ ] Kopf, Seitenleiste, Fuß, Controls und Vorschau sehen in Level Time, Cooldown Time, Battle Time und Stream Goal gleich aus (Konsistenz-Board im Audit-Clickdummy, Modus „Nachher“).
- [ ] Kein neuer Reiter für ein Klassen-Addon; keine neue Abstands-Konstante außerhalb der Tokens.
- [ ] Neue Texte: Tooltip in allen vier Sprachen, keine feste Breite (fr/es +30 %).

## Sprites und Kampf-Lesbarkeit

- [ ] Silhouette-Test 48 px (schwarz auf hell, weiß auf dunkel) bestanden.
- [ ] 150-ms-Test: Stufen-Wechsel auf dunklem Raid-Boden, hellem Schnee/Heilig-Effekt und chaotischem Boss-Hintergrund in der Sprite-Werkstatt (Tab 2) kurz eingeblendet: Stufe und Max sind sofort unterscheidbar.
- [ ] Basis-Schicht (`BLEND`) und Leucht-Schicht (`ADD`) getrennt; Max ist das stärkste Bild; Max-Puls läuft, solange Max gilt.
- [ ] FlipBook: Raster teilt die Kantenlänge ohne Rest, 2 px Gutter je Kachel, FPS und Loop im Manifest.

## Ingame (Ticket-Label 8, „Im Spiel prüfen“)

- [ ] UI-Scale 0,64 / 0,8 / 1,0: keine verschwindenden Haarlinien, kein abgeschnittener Text.
- [ ] Forever, Era, Retail je einmal geöffnet (`## Interface`-Flavors), keine Lua-Fehler (`/console scriptErrors 1`).
- [ ] Keine doppelten Controls (dieselbe Einstellung an zwei Stellen) und keine „Vorschau“-Knöpfe ohne dauerhafte Vorschau.
