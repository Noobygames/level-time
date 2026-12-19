# UX-Audit der Level-Time-Suite

Stand des Audits vom 2026-12-18, vor der Umsetzung (Epic LT-772). Befunde und „Vorher“-Bilder zeigen den alten Zustand.

Isolierter Ordner: ändert keine Addon-Datei, steht in `.pkgmeta` unter `ignore`.

| Pfad | Inhalt |
|---|---|
| `index.html` (+ `app.css`, `app.js`, `art.js`, `audit-data.js`, `data.js`) | Vorher/Nachher-Clickdummy, ohne Build-Schritt. Wegen der Bilder über einen lokalen Server öffnen: `python -m http.server 18765` in diesem Ordner, dann `http://127.0.0.1:18765/`. Startzustand per Hash, z. B. `#tab=hud&mode=after&addon=CooldownTime_Core`. |
| `assets-before/` | Echte Bestandsgrafiken als PNG (Export aus den TGA), Aura-Kontaktbögen je Schadensart, Ring-Lagen, Spiel-Screenshots aus `curseforge/`. |
| `pipeline/build_sprites.py` | Stand des Audits; die gepflegte Kopie liegt in `tools/sprites/` (`make sprites-check`). Sprite-Pipeline: `selftest`, `validate [--strict]`, `export-before`, `build [--install]`. Konfiguration `pipeline/suite.json`. |
| `pipeline/grid_lint.py` | Raster-Prüfung für `SetPoint`-Offsets; gepflegte Kopie `tools/gridlint/` (`make gridlint`). |
| `pipeline/masters/` | Demo-Master: die Bestands-Sprites mit Saum-Befund, um `build` am echten Material zu beweisen. Neue Master (1024/2048 px) kommen hierher, je Addon ein Ordner. |
| `pipeline/build/` | Ausgabe von `build`: 32-Bit-TGA, `SpriteManifest.lua` je Addon, `contact_sheet.html`. |
| `pipeline/reports/validation.json` | Befunde aller 2.248 Texturen; `baseline.json` = bekannte Altlasten für `validate --strict`. |
| `standards/` | `ART_BIBLE.md`, `UI_DESIGN_SYSTEM.md`, `CLAUDE_RULES_PROPOSAL.md`, `QUALITY_GATE_CHECKLIST.md`. |

`data.js` ist generiert (aus `docs/clickdummy/project/options-data.json`, `CooldownTime_Core/UI/AuraStyleData.lua`, `pipeline/reports/validation.json`); nach neuem `validate` den Abschnitt `window.VALIDATION` neu schreiben.

Prüfung des Clickdummys: `npx impeccable detect --no-advisory "http://127.0.0.1:18765/index.html#tab=…"` für `menus`, `hud`, `board` (Stand 2026-12-18: 0 Befunde in allen Ansichten; Hinweis „flat-type-hierarchy“ bleibt, weil DESIGN.md die Schriftgrößen 12/13/16 festlegt).
