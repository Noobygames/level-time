# Vorschlag: Regelblock für CLAUDE.md

Zum Übernehmen in die Root-`CLAUDE.md` (Abschnitt „Conventions“ oder eigener Abschnitt). Englisch wie die übrige CLAUDE.md, kurz gehalten (Token-Kosten).

```markdown
## Suite design (all addons)

- One design language for every addon in this repo. Sources: `docs/clickdummy/DESIGN.md` (tokens, spacing, sizes),
  `ux-audit-clickdummy-wow/standards/UI_DESIGN_SYSTEM.md` (shell, disclosure, pixel rules),
  `ux-audit-clickdummy-wow/standards/ART_BIBLE.md` (sprites, palettes, stack escalation).
- Spacing only via `Widgets` tokens (4/8/12/16, rows 28/32, header 40). No new local `*_GAP`/`*_PAD` constants;
  `SetPoint` offsets are 0, a token or a named constant with a reason. 1-2 px only for borders/hairlines.
- Hairlines and 1 px borders through one `Widgets` helper using `PixelUtil`.
- New widgets live in `LevelTimer_Core/Lib/` and are shared via `Embed`; never copy a widget into an addon folder.
- Settings pages: max 6-7 basic controls per section, the rest `advanced = true`; every visible effect has the
  side-panel live preview; no "Preview" buttons that flash for a few seconds.
- Class addons (e.g. `ShamanTimeForever/`) add pages under Cooldown Time, never a new top-level tab.
- Sprites: two layers (base `BLEND` + glow `ADD`); palettes, motifs and the 1..Max escalation grammar from
  ART_BIBLE.md; Max adds a new shape and enough light or lit area (`TestAuraMaxAddsLight`: +35 %, Sides +25 %, layered shapes +5 %). Run
  `make sprites-check` after `make artwork` or any new texture
  (fails only on findings not in `tools/sprites/reports/baseline.json`).
- Blend mode and FlipBook rows/cols come from the generated `SpriteManifest.lua`, never hard-coded.

### Hard stops (stop and ask instead of shipping)

- A new screen or control without a matching click-dummy screen.
- A sprite that fails the 48 px silhouette test, uses ADD only, or whose Max image fails `TestAuraMaxAddsLight` in `tools/artwork`.
- A new spacing value outside the token scale, a fixed width for localized text, or a second visual style
  (colors, borders, fonts) for one addon.
- Neon/glassmorphism/emoji styling, radial default glows as the only design element, or a stack signal that is
  only a number.
- Validator errors (`NOT_POW2`, `TOO_LARGE`, `EDGE_CLIPPED`, `GUTTER_BLEED`, `NO_BLEED`/`DARK_FRINGE` on BLEND).
```

## Begründung je Regel

| Regel | Beleg im Repo |
|---|---|
| Nur Tokens | Off-Grid-Konstanten in `StreamGoal/Window/BingoPage.lua:22-30`, `StreamGoal/Window/Manager.lua:24,28`, `BattleTime/UI/BattlegroundOverview.lua:56,59`, `BattleTime/UI/BattlegroundMapTimers.lua:13`, lokales `GAP` in `CooldownTime_Core/UI/StackAuraPreview.lua:20` |
| PixelUtil | 0 Treffer in allen Addons, obwohl in Forever vorhanden |
| Seiten statt Reiter | Reiterzeile mit 12 Einträgen inkl. „Shaman Time Forever“ (`assets-before/screenshots/settings-auras.png`) |
| Zwei Schichten | `CooldownTime_Core/UI/AuraSprites.lua:55` setzt jede Aura-Textur auf `ADD` |
| Max am deutlichsten | Max-Bild bringt in 3 von 20 gemessenen Stilen höchstens +10 % Licht über Stufe 5 (Max-Bögen mit Intensität 0,1, `tools/artwork/aura_styles_nature.go:53-58`) |
| Validator | 5 BLEND-Texturen ohne Color Bleeding, 2 mit dunklem Saum, 9 abgeschnittene Aura-Bilder bei 2.248 geprüften (`pipeline/reports/validation.json`, Altlasten in `baseline.json`) |
