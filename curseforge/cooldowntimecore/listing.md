# CurseForge listing: Cooldown Time Core

Values for the CurseForge and Wago project forms.

## General

- **Project name:** Cooldown Time Core
- **Logo:** `logo.png` (512x512, own artwork; regenerate with `make artwork`, `tools/artwork/draw_cooldown_family.go`)
- **Summary:** Shared engine for Cooldown Time and its class addons (bars, aura alerts, stack auras). Installed automatically with them.
- **Class:** Addons
- **Main category:** Libraries (Wago too); comments allowed; distribution to 3rd party allowed; source GitHub, no automatic packaging (the release workflow packs the subfolder)
- **License:** Apache License 2.0 (same as `LICENSE` in the repository)
- **Game versions:** WoW Forever, Classic Era, TBC Anniversary, Retail (the `## Interface:` line of `CooldownTime_Core.toc` decides)

## Description

Content of `description.md`.

## Relations

Cooldown Time and Shaman Time Forever list it as required dependency in their `.pkgmeta`; it depends on `level-time-core`.

## Created projects (2026-12-12)

- CurseForge: project ID **1870088** (slug `cooldown-time-core`), waiting for moderation until the first file
- Wago: project ID **BNBwpe6x**, https://addons.wago.io/addons/cooldown-time-core
- Both IDs are in `CooldownTime_Core.toc`; the release workflow packs the folder from its own history (`CooldownTime_Core/.pkgmeta`).
