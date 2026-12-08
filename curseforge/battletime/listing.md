# CurseForge listing: Battle Time

Values for the CurseForge project form.

## General

- **Project name:** Battle Time
- **Logo:** `logo.png` (512x512, own artwork, no Blizzard assets; regenerate with `make artwork`)
- **Summary:** Battleground capture timers for bases and towers, a Shift+Tab scoreboard and a match history with win rate and honor. For WoW Forever and Classic.
- **Class:** Addons
- **Main category:** PvP > Battleground (additional: PvP, Map & Minimap; Wago: PvP, Map & Minimap); comments allowed; distribution to 3rd party allowed; source GitHub, no automatic packaging (the release workflow packs the subfolder)

## Description

Content of `description.md`.

## License

Apache License 2.0 (same as `LICENSE` in the repository).

## Game versions

Pick the versions listed under `## Interface:` in `LevelTimer.toc`.

## After approval

CurseForge project created 2026-12-07, ID **1858238** (awaiting moderation until the first file). Wago project `b6XypjKp` (same texts and logo). Both IDs are in `BattleTime/BattleTime.toc`.

Relations come from `.pkgmeta` on every release: Battle Time requires "Level Time Core" (`level-time-core`) and has "Level Time" as optional dependency; Level Time requires Core and lists Battle Time as optional dependency (players install Battle Time themselves; Level Time runs without it). The release workflow packs Battle Time from its own folder history.
