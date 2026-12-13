# CurseForge listing: Shaman Time Forever

Values for the CurseForge and Wago project forms.

## General

- **Project name:** Shaman Time Forever
- **Logo:** `logo.png` (512x512, own artwork; regenerate with `make artwork`, `tools/artwork/draw_cooldown_family.go`)
- **Summary:** Ready-made shaman alerts for WoW Forever: missing shield and weapon imbue, procs, Maelstrom stacks, cooldowns and trinkets.
- **Class:** Addons
- **Main category:** Class: Shaman (additional: Buffs & Debuffs, Combat; Wago: Buffs & Debuffs, Combat); comments allowed; distribution to 3rd party allowed; source GitHub, no automatic packaging (the release workflow packs the subfolder)
- **License:** Apache License 2.0 (same as `LICENSE` in the repository)
- **Game versions:** WoW Forever only (`## Interface: 16001`; Wago may list Forever under Classic, pick what the form offers)

## Description

Content of `description.md`.

## Relations

Required dependencies `level-time-core`, `cooldown-time-core`; optional `cooldown-time`, `level-time` (from `ShamanTimeForever/.pkgmeta`).

## Created projects (2026-12-12)

- CurseForge: project ID **1870092** (slug `shaman-time-forever`), main category Class > Shaman, additional Buffs & Debuffs and Combat; waiting for moderation until the first file
- Wago: project ID **L6JbR96v**, https://addons.wago.io/addons/shaman-time-forever (Buffs & Debuffs, Combat)
- Both IDs are in `ShamanTimeForever.toc`; the release workflow packs the folder from its own history (`ShamanTimeForever/.pkgmeta`).
