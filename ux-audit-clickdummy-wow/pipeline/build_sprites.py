#!/usr/bin/env python3
"""Suite-weite Sprite-Pipeline für alle Addons im Repo (Level Time, Battle Time, Cooldown Time, Stream Goal, ...).

Befehle (alle schreiben nur unter --out bzw. in den Audit-Ordner, nie in Addon-Ordner, außer `build --install`):

  validate      Prüft alle Texturen der Addons (Power-of-2, <= 1024, Alpha, Rand, dunkle Säume bei BLEND,
                fehlendes Color-Bleeding, FlipBook-Abstände) und schreibt einen JSON-Bericht.
  export-before Exportiert die bestehenden Texturen als PNG (je Addon) plus Kontaktbögen für die Aura-Ordner.
  build         Verarbeitet Master-Bilder (masters/<Addon>/<name>.png + optional <name>.json) zu WoW-fertigen
                32-Bit-TGA (unkomprimiert, 8-Bit-Alpha, Alpha-Dilation), optional BLP über Hook, je Addon ein
                Lua-Manifest und einen suite-weiten HTML-Kontaktbogen (hell / dunkel / chaotisch).
  selftest      Eingebaute Prüfungen der Kernfunktionen (Dilation, Größen, Gutter, Manifest).

Master-Sidecar <name>.json (alle Felder optional):
  {"size": 256, "blend": "ADD", "grid": [4, 4], "fps": 24, "loop": true, "tiling": false, "outline": false}
  Für FlipBooks wird jede Kachel einzeln auf (size/cols x size/rows) skaliert und mit Gutter neu gesetzt.

Benötigt: Python 3.9+, Pillow, numpy.
"""
from __future__ import annotations

import argparse
import fnmatch
import html
import json
import os
import shutil
import subprocess
import sys
from dataclasses import dataclass, field, asdict
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
DEFAULT_CONFIG = HERE / "suite.json"
POW2 = (8, 16, 32, 64, 128, 256, 512, 1024)
AURA_DIR_MARK = "/Media/Auras/"
CHAOS_TILE = 24  # Kachelgröße des chaotischen Kontaktbogen-Hintergrunds


# ---------------------------------------------------------------- Konfiguration

def load_config(path: Path) -> dict:
    with open(path, encoding="utf-8") as f:
        return json.load(f)


def rel(path: Path, root: Path) -> str:
    return path.resolve().relative_to(root.resolve()).as_posix()


def blend_for(relpath: str, cfg: dict) -> str:
    for pattern, mode in cfg["blend_rules"]:
        if fnmatch.fnmatch(relpath, pattern):
            return mode
    return "BLEND"


def is_pow2(n: int) -> bool:
    return n > 0 and (n & (n - 1)) == 0


def next_pow2(n: int, max_size: int) -> int:
    for p in POW2:
        if p >= n:
            return min(p, max_size)
    return max_size


# ---------------------------------------------------------------- Bildprüfungen

@dataclass
class Finding:
    file: str
    addon: str
    blend: str
    size: tuple
    issues: list = field(default_factory=list)


def rgba(path: Path) -> np.ndarray:
    return np.asarray(Image.open(path).convert("RGBA")).astype(np.int32)


def check_image(a: np.ndarray, blend: str, tiling: bool, lim: dict, grid=None, outline: bool = False) -> list:
    """Liefert Liste von (Code, Text). Reine Funktion: auch vom Selbsttest genutzt."""
    issues = []
    h, w = a.shape[:2]
    if not (is_pow2(w) and is_pow2(h)):
        issues.append(("NOT_POW2", f"{w}x{h} ist keine Zweierpotenz"))
    if max(w, h) > lim["max_size"]:
        issues.append(("TOO_LARGE", f"{w}x{h} > {lim['max_size']}"))
    alpha = a[..., 3]
    if alpha.min() == 255 and not tiling:
        issues.append(("NO_ALPHA", "kein transparenter Pixel; für Sprites fast immer falsch"))
    if not tiling:
        border = np.concatenate([alpha[0], alpha[-1], alpha[:, 0], alpha[:, -1]])
        if (border > lim["edge_alpha"]).mean() > lim["edge_share"]:
            issues.append(("EDGE_CLIPPED", "deckende Pixel am Bildrand: Glow/Silhouette abgeschnitten"))
    if blend == "BLEND" and not outline:  # outline: dunkle Kontur ist gewollt (suite.json "outline")
        clear = alpha == 0
        if clear.any() and (a[..., :3][clear].sum(axis=1) == 0).mean() > 0.9:
            issues.append(("NO_BLEED", "RGB unter Alpha 0 ist schwarz: beim Skalieren dunkler Saum (Dilation fehlt)"))
        semi = (alpha > 30) & (alpha < 255)
        if semi.any():
            luma = a[..., :3][semi].mean(axis=1)
            if (luma < lim["dark_fringe_luma"]).mean() > lim["dark_fringe_share"]:
                issues.append(("DARK_FRINGE", "halbtransparente Kante fast schwarz (sichtbarer Halo auf hellem Grund)"))
    if grid:
        issues += check_gutter(alpha, grid, lim["flipbook_gutter_px"])
    return issues


def check_gutter(alpha: np.ndarray, grid, gutter: int) -> list:
    cols, rows = grid
    h, w = alpha.shape
    if w % cols or h % rows:
        return [("GRID_UNEVEN", f"{w}x{h} nicht ohne Rest in {cols}x{rows} teilbar")]
    cw, ch = w // cols, h // rows
    bad = []
    for r in range(rows):
        for c in range(cols):
            cell = alpha[r * ch:(r + 1) * ch, c * cw:(c + 1) * cw]
            ring = np.concatenate([cell[:gutter].ravel(), cell[-gutter:].ravel(),
                                   cell[:, :gutter].ravel(), cell[:, -gutter:].ravel()])
            if ring.max() > 0:
                bad.append(r * cols + c + 1)
    return [("GUTTER_BLEED", f"Kachel(n) {bad} berühren den {gutter}-px-Rand")] if bad else []


# ---------------------------------------------------------------- Verarbeitung

def shift(arr: np.ndarray, dy: int, dx: int) -> np.ndarray:
    """Verschiebt ohne Umlauf (np.roll würde Farbe vom gegenüberliegenden Rand holen); frei = 0."""
    out = np.zeros_like(arr)
    h, w = arr.shape[:2]
    out[max(dy, 0):h + min(dy, 0), max(dx, 0):w + min(dx, 0)] = arr[max(-dy, 0):h - max(dy, 0), max(-dx, 0):w - max(dx, 0)]
    return out


DILATE_SEED_ALPHA = 16  # Pixel darunter tragen nach Skalierung kaum verlässliche Farbe; sie werden mit aufgefüllt


def dilate(a: np.ndarray, passes: int = 0) -> np.ndarray:
    """Color Bleeding: RGB voll transparenter Pixel aus Nachbarn mit Farbe auffüllen (Alpha bleibt unverändert).
    passes=0: so lange, bis alles gefüllt ist; Rest (komplett leeres Bild) bekommt die Durchschnittsfarbe."""
    out = a.astype(np.float64).copy()
    known = out[..., 3] >= DILATE_SEED_ALPHA
    if known.all() or not known.any():
        return out.astype(np.uint8)
    rgb = out[..., :3] * known[..., None]
    limit = passes or (max(a.shape[:2]) * 2)
    for _ in range(limit):
        if known.all():
            break
        acc = np.zeros_like(rgb)
        cnt = np.zeros(known.shape)
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1)):
            acc += shift(rgb, dy, dx)
            cnt += shift(known.astype(np.float64), dy, dx)
        fill = (~known) & (cnt > 0)
        rgb[fill] = acc[fill] / cnt[fill][:, None]
        known = known | fill
    if not known.all():
        rgb[~known] = rgb[known].mean(axis=0)
    out[..., :3] = rgb
    return np.clip(out, 0, 255).astype(np.uint8)


def resize_rgba(img: Image.Image, size: tuple) -> Image.Image:
    """Premultiplied in Float skalieren (kein uint8-Abschneiden), damit transparente Pixel keine dunkle Farbe in die
    Kante ziehen. Gleiche Größe: Bild unverändert zurück."""
    img = img.convert("RGBA")
    if img.size == tuple(size):
        return img
    a = np.asarray(img).astype(np.float32) / 255.0
    pm = a.copy()
    pm[..., :3] *= pm[..., 3:4]
    small = np.stack([np.asarray(Image.fromarray(pm[..., i], "F").resize(size, Image.LANCZOS), dtype=np.float32)
                      for i in range(4)], axis=-1)
    al = np.clip(small[..., 3:4], 0, 1)
    rgb = np.where(al > 1e-4, small[..., :3] / np.maximum(al, 1e-4), 0)
    res = np.concatenate([np.clip(rgb, 0, 1), al], axis=-1)
    return Image.fromarray((res * 255).round().astype(np.uint8), "RGBA")


def pack_flipbook(img: Image.Image, grid, size: int, gutter: int) -> Image.Image:
    cols, rows = grid
    sw, sh = img.width // cols, img.height // rows
    cw, ch = size // cols, size // rows
    out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    for r in range(rows):
        for c in range(cols):
            cell = img.crop((c * sw, r * sh, (c + 1) * sw, (r + 1) * sh))
            fitted = resize_rgba(cell, (cw - 2 * gutter, ch - 2 * gutter))
            out.paste(fitted, (c * cw + gutter, r * ch + gutter))
    return out


def needs_uncompressed(a: np.ndarray, lim: dict) -> bool:
    """Entscheidungsregel BLP: weiche Verläufe (viele Alpha-Stufen) = unkomprimiert, sonst DXT5 erlaubt."""
    levels = np.unique(a[..., 3][(a[..., 3] > 0) & (a[..., 3] < 255)])
    return len(levels) >= lim["soft_alpha_levels_for_uncompressed"]


def write_tga(img: Image.Image, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    img.convert("RGBA").save(path, format="TGA", rle=False)  # 32 Bit, unkomprimiert


def run_blp_hook(cfg: dict, tga: Path, uncompressed: bool) -> str:
    blp = cfg.get("blp", {})
    if not blp.get("command"):
        return "tga-only"
    fmt = blp["format_uncompressed"] if uncompressed else blp["format_dxt5"]
    out = tga.with_suffix(".blp")
    args = [x.replace("{in}", str(tga)).replace("{out}", str(out)).replace("{format}", fmt) for x in blp["command"]]
    subprocess.run(args, check=True)
    return out.name


def lua_escape(text: str) -> str:
    return text.replace("\\", "\\\\").replace('"', '\\"')


def lua_manifest(addon: str, entries: list) -> str:
    lines = [f"-- Automatisch erzeugt von build_sprites.py ({addon}); nicht von Hand ändern.",
             "-- path, width, height, cols, rows, frames, fps, loop, blend (BLEND = Basis/Silhouette, ADD = Leuchten)",
             "local _, ns = ...", "ns.SpriteManifest = {"]
    for e in sorted(entries, key=lambda e: e["key"]):
        lines.append(
            f'  ["{e["key"]}"] = {{ path = "{lua_escape(e["path"])}", width = {e["width"]}, height = {e["height"]}, '
            f'cols = {e["cols"]}, rows = {e["rows"]}, frames = {e["frames"]}, fps = {e["fps"]}, '
            f'loop = {"true" if e["loop"] else "false"}, blend = "{e["blend"]}" }},')
    lines.append("}")
    return "\n".join(lines) + "\n"


def build(masters: Path, out: Path, cfg: dict, install_root: Path | None = None) -> list:
    lim = cfg["limits"]
    results, per_addon = [], {}
    for src in sorted(masters.rglob("*.png")):
        addon = src.relative_to(masters).parts[0]
        meta_path = src.with_suffix(".json")
        meta = json.load(open(meta_path, encoding="utf-8")) if meta_path.exists() else {}
        img = Image.open(src).convert("RGBA")
        blend = meta.get("blend", "BLEND")
        grid = tuple(meta["grid"]) if meta.get("grid") else None
        size = meta.get("size") or next_pow2(max(img.size), lim["max_size"])
        if size not in POW2 or size > lim["max_size"]:
            raise SystemExit(f"{src}: size {size} nicht erlaubt (Zweierpotenz <= {lim['max_size']})")
        if grid:
            sprite = pack_flipbook(img, grid, size, lim["flipbook_gutter_px"])
        else:
            w = size if img.width >= img.height else next_pow2(round(size * img.width / img.height), size)
            h = size if img.height >= img.width else next_pow2(round(size * img.height / img.width), size)
            sprite = resize_rgba(img, (w, h))
        arr = dilate(np.asarray(sprite))
        issues = check_image(arr.astype(np.int32), blend, meta.get("tiling", False), lim, grid, meta.get("outline", False))
        name = src.relative_to(masters / addon).with_suffix(".tga")
        target = out / addon / "Media" / "Sprites" / name
        write_tga(Image.fromarray(arr, "RGBA"), target)
        uncompressed = needs_uncompressed(arr.astype(np.int32), lim)
        blp = run_blp_hook(cfg, target, uncompressed)
        if install_root:
            dest = install_root / addon / "Media" / "Sprites" / name
            dest.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(target, dest)
        cols, rows = grid or (1, 1)
        key = name.with_suffix("").as_posix()
        entry = {"key": key, "path": f"Interface\\AddOns\\{addon}\\Media\\Sprites\\" + key.replace("/", "\\"),
                 "width": arr.shape[1], "height": arr.shape[0], "cols": cols, "rows": rows,
                 "frames": meta.get("frames", cols * rows), "fps": meta.get("fps", 0), "loop": meta.get("loop", True),
                 "blend": blend}
        per_addon.setdefault(addon, []).append(entry)
        results.append({"addon": addon, "file": rel(target, out), "blend": blend, "size": [arr.shape[1], arr.shape[0]],
                        "grid": list(grid) if grid else None, "issues": issues,
                        "blp": "unkomprimiert Pflicht (weicher Verlauf)" if uncompressed else "DXT5 erlaubt",
                        "blp_out": blp, "src": str(src)})
    for addon, entries in per_addon.items():
        (out / addon).mkdir(parents=True, exist_ok=True)
        (out / addon / "SpriteManifest.lua").write_text(lua_manifest(addon, entries), encoding="utf-8", newline="\n")
    return results


# ---------------------------------------------------------------- Bestand prüfen / exportieren

def iter_textures(root: Path, cfg: dict):
    for addon, dirs in cfg["addon_roots"].items():
        for d in dirs:
            base = root / d
            if not base.exists():
                continue
            for p in sorted(base.rglob("*")):
                if p.suffix.lower() in (".tga", ".blp", ".png"):
                    yield addon, p


def validate(root: Path, cfg: dict) -> dict:
    lim, tiling, outline = cfg["limits"], set(cfg.get("tiling", [])), set(cfg.get("outline", []))
    findings, summary = [], {}
    for addon, p in iter_textures(root, cfg):
        r = rel(p, root)
        s = summary.setdefault(addon, {"textures": 0, "with_issues": 0, "codes": {}})
        s["textures"] += 1
        if p.suffix.lower() == ".blp":
            issues = [("BLP_UNCHECKED", "BLP wird ohne Konverter nicht geprüft")]
            size = (0, 0)
            blend = blend_for(r, cfg)
        else:
            a = rgba(p)
            blend = blend_for(r, cfg)
            size = (a.shape[1], a.shape[0])
            issues = check_image(a, blend, r in tiling, lim, outline=r in outline)
        if issues:
            s["with_issues"] += 1
            for code, _ in issues:
                s["codes"][code] = s["codes"].get(code, 0) + 1
            findings.append(asdict(Finding(r, addon, blend, size, [f"{c}: {t}" for c, t in issues])))
    return {"summary": summary, "findings": findings}


def finding_keys(report: dict) -> set:
    """Befunde als "Datei|Code", für den Vergleich mit der Baseline (bekannte Altlasten blockieren nicht)."""
    return {f"{f['file']}|{i.split(':')[0]}" for f in report["findings"] for i in f["issues"]}


def contact_sheet(images: list, cols: int, cell: int, bg=(18, 18, 22, 255)) -> Image.Image:
    rows = (len(images) + cols - 1) // cols
    sheet = Image.new("RGBA", (cols * cell, rows * cell), bg)
    for i, im in enumerate(images):
        im = im.convert("RGBA")
        im.thumbnail((cell - 4, cell - 4))
        x, y = (i % cols) * cell + (cell - im.width) // 2, (i // cols) * cell + (cell - im.height) // 2
        sheet.alpha_composite(im, (x, y))
    return sheet


def export_before(root: Path, out: Path, cfg: dict, aura_singles: tuple) -> dict:
    """Nicht-Aura-Texturen einzeln als PNG; Aura-Ordner je Schadensart als Kontaktbogen (alle Bilder) plus
    Einzelbilder der Formen aus aura_singles (für Vorher/Nachher-Vergleiche im Clickdummy)."""
    index, aura_groups = {}, {}
    for addon, p in iter_textures(root, cfg):
        r = rel(p, root)
        if p.suffix.lower() == ".blp":
            continue
        if AURA_DIR_MARK in "/" + r:
            theme = p.parent.name
            aura_groups.setdefault((addon, theme), []).append(p)
            stem = p.stem.split("_")
            if len(stem) == 3 and stem[1] in aura_singles:
                dest = out / addon / "Auras" / theme / (p.stem + ".png")
            else:
                continue
        else:
            dest = out / addon / (p.relative_to(root).as_posix().replace("/", "__").rsplit(".", 1)[0] + ".png")
        dest.parent.mkdir(parents=True, exist_ok=True)
        Image.open(p).convert("RGBA").save(dest)
        index.setdefault(addon, []).append({"src": r, "png": rel(dest, out.parent), "blend": blend_for(r, cfg)})
    for (addon, theme), files in sorted(aura_groups.items()):
        sheet = contact_sheet([Image.open(f) for f in sorted(files)], 22, 48)
        dest = out / addon / "Auras" / f"{theme}__contact_sheet.png"
        sheet.save(dest)
        index.setdefault(addon, []).append({"src": f"{addon}/Media/Auras/{theme} ({len(files)} Bilder)",
                                            "png": rel(dest, out.parent), "blend": "ADD", "sheet": True})
    (out / "index.json").write_text(json.dumps(index, indent=1, ensure_ascii=False), encoding="utf-8", newline="\n")
    return index


def chaos_background(w: int, h: int) -> Image.Image:
    rng = np.random.default_rng(7)
    tiles = rng.integers(0, 255, (h // CHAOS_TILE + 1, w // CHAOS_TILE + 1, 3))
    tiles[..., 0] = np.maximum(tiles[..., 0], 120)  # warme, feuerartige Bossflächen
    big = np.kron(tiles, np.ones((CHAOS_TILE, CHAOS_TILE, 1)))[:h, :w]
    return Image.fromarray(np.dstack([big, np.full((h, w), 255)]).astype(np.uint8), "RGBA")


def preview_html(results: list, out: Path) -> Path:
    """Suite-weiter Kontaktbogen: jedes Sprite auf hellem, dunklem und chaotischem Grund, mit Blend-Modus."""
    rows = []
    for r in results:
        png = out / (r["file"].rsplit(".", 1)[0] + ".preview.png")
        Image.open(out / r["file"]).save(png)
        mode = "plus-lighter" if r["blend"] == "ADD" else "normal"
        cells = "".join(f'<td class="{bg}"><img src="{html.escape(rel(png, out))}" style="mix-blend-mode:{mode}"></td>'
                        for bg in ("light", "dark", "chaos"))
        issues = "<br>".join(f"{c}: {t}" for c, t in r["issues"]) or "ok"
        rows.append(f"<tr><th>{html.escape(r['addon'])}<br><small>{html.escape(r['file'])}<br>{r['blend']} · "
                    f"{r['size'][0]}x{r['size'][1]} · {html.escape(r['blp'])}</small></th>{cells}"
                    f"<td class='iss'>{html.escape(issues)}</td></tr>")
    chaos_background(256, 256).save(out / "_chaos.png")
    page = ("<!DOCTYPE html><html lang='de'><meta charset='utf-8'><title>Sprite-Kontaktbogen</title><style>"
            "body{background:#0b0b0e;color:#f2f2f2;font:13px/1.4 system-ui,sans-serif;margin:16px}"
            "table{border-collapse:collapse}td,th{border:1px solid #333;padding:8px;vertical-align:middle}"
            "th{text-align:left;font-weight:600;color:#ffd100}small{color:#c8c8c8;font-weight:400}"
            ".light{background:#e8e4da}.dark{background:#101014}.chaos{background:url(_chaos.png)}"
            "img{display:block;max-width:128px;max-height:128px}.iss{color:#c8c8c8;max-width:320px}"
            "</style><h1>Sprite-Kontaktbogen</h1><table><tr><th>Sprite</th><th>Hell</th><th>Dunkel</th>"
            "<th>Chaotisch</th><th>Prüfung</th></tr>" + "".join(rows) + "</table></html>")
    path = out / "contact_sheet.html"
    path.write_text(page, encoding="utf-8", newline="\n")
    return path


# ---------------------------------------------------------------- Selbsttest

def selftest() -> None:
    lim = load_config(DEFAULT_CONFIG)["limits"]
    # Dilation: transparente Pixel erben Farbe, Alpha bleibt
    a = np.zeros((8, 8, 4), np.uint8)
    a[3:5, 3:5] = (200, 100, 50, 255)
    d = dilate(a)
    assert (d[..., 3] == a[..., 3]).all(), "Alpha verändert"
    assert tuple(d[0, 0, :3]) == (200, 100, 50), f"Dilation füllt nicht: {d[0, 0]}"
    assert check_image(a.astype(np.int32), "BLEND", False, lim)[0][0] == "NO_BLEED"
    assert not [i for i in check_image(d.astype(np.int32), "BLEND", False, lim) if i[0] == "NO_BLEED"]
    # Größen
    assert check_image(np.zeros((48, 64, 4), np.int32), "ADD", False, lim)[0][0] == "NOT_POW2"
    assert next_pow2(300, 1024) == 512 and next_pow2(3000, 1024) == 1024
    # Rand / Gutter
    edge = np.zeros((16, 16, 4), np.int32)
    edge[:, 0, 3] = 255
    assert any(c == "EDGE_CLIPPED" for c, _ in check_image(edge, "ADD", False, lim))
    assert check_gutter(edge[..., 3], (2, 2), 2)[0][0] == "GUTTER_BLEED"
    src = Image.new("RGBA", (64, 64), (255, 255, 255, 255))
    packed = np.asarray(pack_flipbook(src, (2, 2), 64, 2))
    assert not check_gutter(packed[..., 3].astype(np.int32), (2, 2), 2), "pack_flipbook lässt keinen Rand"
    # Weißer Master mit weichem radialem Alpha: nach Skalierung + Dilation bleibt RGB weiß (kein Saum aus der Pipeline)
    yy, xx = np.mgrid[0:256, 0:256]
    soft = np.clip(1 - np.hypot(xx - 128, yy - 128) / 100, 0, 1)
    white = np.dstack([np.full((256, 256, 3), 255.0), soft * 255]).astype(np.uint8)
    out = dilate(np.asarray(resize_rgba(Image.fromarray(white, "RGBA"), (64, 64))))
    assert out[..., :3].min() >= 250, f"Pipeline erzeugt dunklen Saum: min RGB {out[..., :3].min()}"
    assert resize_rgba(Image.fromarray(white, "RGBA"), (256, 256)).tobytes() == Image.fromarray(white, "RGBA").tobytes()
    # Entscheidungsregel BLP
    grad = np.zeros((1, 256, 4), np.int32)
    grad[0, :, 3] = np.arange(256)
    assert needs_uncompressed(grad, lim) and not needs_uncompressed(np.full((4, 4, 4), 255, np.int32), lim)
    # Manifest
    lua = lua_manifest("X", [{"key": "a/b", "path": "p", "width": 64, "height": 64, "cols": 4, "rows": 4,
                              "frames": 16, "fps": 24, "loop": True, "blend": "ADD"}])
    assert '["a/b"]' in lua and 'blend = "ADD"' in lua and "loop = true" in lua
    assert lua_escape("Interface\\AddOns") == "Interface\\\\AddOns", "Lua-Pfad nicht escaped"
    print("selftest ok")


# ---------------------------------------------------------------- CLI

def main(argv=None) -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("command", choices=("validate", "export-before", "build", "selftest"))
    ap.add_argument("--root", type=Path, default=HERE.parents[1], help="Repo-Wurzel")
    ap.add_argument("--config", type=Path, default=DEFAULT_CONFIG)
    ap.add_argument("--out", type=Path, help="Ausgabeordner")
    ap.add_argument("--masters", type=Path, default=HERE / "masters")
    ap.add_argument("--aura-singles", default="Ring,Capsule", help="Formen, die export-before einzeln exportiert")
    ap.add_argument("--install", action="store_true", help="build: TGA zusätzlich in <root>/<Addon>/Media/Sprites kopieren")
    ap.add_argument("--strict", action="store_true",
                    help="validate: Exit-Code 1 bei Befunden, die nicht in der Baseline stehen; build: bei jedem Befund")
    ap.add_argument("--baseline", type=Path, default=HERE / "reports" / "baseline.json")
    ap.add_argument("--write-baseline", action="store_true", help="validate: aktuelle Befunde als Baseline speichern")
    args = ap.parse_args(argv)
    if args.command == "selftest":
        selftest()
        return 0
    cfg = load_config(args.config)
    if args.command == "validate":
        report = validate(args.root, cfg)
        out = args.out or HERE / "reports" / "validation.json"
        out.parent.mkdir(parents=True, exist_ok=True)
        out.write_text(json.dumps(report, indent=1, ensure_ascii=False), encoding="utf-8", newline="\n")
        for addon, s in report["summary"].items():
            print(f"{addon:26} {s['textures']:5} Texturen, {s['with_issues']:4} mit Befund {s['codes']}")
        if args.write_baseline:
            args.baseline.write_text(json.dumps(sorted(finding_keys(report)), indent=1), encoding="utf-8", newline="\n")
            print(f"Baseline geschrieben: {args.baseline}")
            return 0
        new = finding_keys(report) - (set(json.load(open(args.baseline))) if args.baseline.exists() else set())
        for key in sorted(new):
            print(f"NEU: {key}")
        return 1 if args.strict and new else 0
    if args.command == "export-before":
        index = export_before(args.root, args.out or HERE.parent / "assets-before", cfg,
                              tuple(args.aura_singles.split(",")))
        print(f"{sum(len(v) for v in index.values())} PNG/Kontaktbögen für {len(index)} Addons")
        return 0
    out = args.out or HERE / "build"
    results = build(args.masters, out, cfg, args.root if args.install else None)
    page = preview_html(results, out)
    bad = [r for r in results if r["issues"]]
    print(f"{len(results)} Sprites gebaut, {len(bad)} mit Befund; Kontaktbogen: {page}")
    return 1 if args.strict and bad else 0


if __name__ == "__main__":
    sys.exit(main())
