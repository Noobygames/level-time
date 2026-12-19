# Transport-Plaketten (Variante A, Hausstil): Goldring mit Fase, dunkle Scheibe mit Licht oben links, Motiv mit
# Verläufen und Kanten. Gezeichnet in 2048 (Kantenglättung durch Herunterskalieren), Ausgabe Master 1024.
import math, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageChops
OUT = sys.argv[1]  # Aufruf: python draw_transport_icons.py <Ordner> (braucht dort mapbg.png für den Vorschaubogen)
N = 2048
C = N / 2

def lerp(a, b, t):
    t = np.clip(t, 0, 1)[..., None]
    return np.array(a, float) * (1 - t) + np.array(b, float) * t

SHADOW = (72, 48, 24)
yy, xx = np.mgrid[0:N, 0:N].astype(float)

def fill(mask_img, colors_fn):
    """Fläche (L-Maske) mit Farbfeld (H x W x 3) als RGBA"""
    rgb = colors_fn()
    a = np.asarray(mask_img, float)
    out = np.dstack([rgb, a]).clip(0, 255).astype(np.uint8)
    return Image.fromarray(out, 'RGBA')

def mask(draw_fn):
    m = Image.new('L', (N, N), 0)
    draw_fn(ImageDraw.Draw(m))
    return m

def over(base, layer):
    base.alpha_composite(layer)

def shadow(m, blur, alpha, dx=0, dy=0):
    s = m.filter(ImageFilter.GaussianBlur(blur)).point(lambda a: int(a * alpha))
    s = ImageChops.offset(s, dx, dy)
    # warmes Dunkelbraun statt Schwarz: auf hellem Grund kein grauer Saum (Prüfung DARK_FRINGE in build_sprites)
    im = Image.new('RGBA', (N, N), SHADOW + (0,)); im.putalpha(s)
    return im

def badge():
    im = Image.new('RGBA', (N, N), (0, 0, 0, 0))
    R = N * 0.44
    outer = mask(lambda d: d.ellipse((C - R, C - R, C + R, C + R), fill=255))
    over(im, shadow(outer, 22, 0.45, 0, 12))
    # Goldring: Verlauf von oben hell nach unten dunkel, dazu Fase innen/außen
    over(im, fill(outer, lambda: lerp((255, 226, 140), (148, 92, 20), (yy - (C - R)) / (2 * R))))
    r2 = R * 0.93
    ring_in = mask(lambda d: d.ellipse((C - r2, C - r2, C + r2, C + r2), fill=255))
    over(im, fill(ring_in, lambda: lerp((176, 116, 34), (250, 208, 112), (yy - (C - r2)) / (2 * r2))))
    r3 = R * 0.84
    over(im, fill(mask(lambda d: d.ellipse((C - r3 - 10, C - r3 - 10, C + r3 + 10, C + r3 + 10), fill=255)),
                  lambda: lerp((90, 56, 12), (60, 36, 8), 0 * yy)))
    disc = mask(lambda d: d.ellipse((C - r3, C - r3, C + r3, C + r3), fill=255))
    dist = np.hypot(xx - (C - r3 * 0.35), yy - (C - r3 * 0.45)) / (r3 * 1.6)
    over(im, fill(disc, lambda: lerp((52, 68, 120), (10, 13, 30), dist)))
    # innerer Schatten oben in der Scheibe
    inner = ImageChops.subtract(disc, ImageChops.offset(disc, 0, 28)).filter(ImageFilter.GaussianBlur(26))
    sh = Image.new('RGBA', (N, N), (0, 0, 0, 0)); sh.putalpha(ImageChops.multiply(inner.point(lambda a: int(a * 0.8)), disc))
    over(im, sh)
    # Glanz oben links auf dem Ring
    gl = mask(lambda d: d.arc((C - R * 0.965, C - R * 0.965, C + R * 0.965, C + R * 0.965), 200, 290, fill=255, width=int(R * 0.035)))
    over(im, fill(gl.filter(ImageFilter.GaussianBlur(6)), lambda: lerp((255, 248, 220), (255, 248, 220), 0 * yy)))
    return im, disc

def zeppelin(im, disc):
    s = N / 1024
    cx, cy = C - 30 * s, C - 60 * s
    w, h = 300 * s, 132 * s
    body = mask(lambda d: d.ellipse((cx - w, cy - h, cx + w, cy + h), fill=255))
    # Leitwerk hinten (oben, unten, seitlich)
    fins = mask(lambda d: (d.polygon([(cx + w * 0.55, cy - h * 0.55), (cx + w + 70 * s, cy - h - 50 * s), (cx + w + 110 * s, cy - h - 50 * s), (cx + w + 70 * s, cy - h * 0.2)], fill=255),
                           d.polygon([(cx + w * 0.55, cy + h * 0.55), (cx + w + 70 * s, cy + h + 50 * s), (cx + w + 110 * s, cy + h + 50 * s), (cx + w + 70 * s, cy + h * 0.2)], fill=255),
                           d.polygon([(cx + w * 0.7, cy - 18 * s), (cx + w + 120 * s, cy - 24 * s), (cx + w + 120 * s, cy + 24 * s), (cx + w * 0.7, cy + 18 * s)], fill=255)))
    gond_box = (cx - 120 * s, cy + h + 46 * s, cx + 110 * s, cy + h + 122 * s)
    gondola = mask(lambda d: d.rounded_rectangle(gond_box, 26 * s, fill=255))
    ropes = mask(lambda d: [d.line([(cx + k * s, cy + h * 0.9), (cx + k * 0.85 * s, gond_box[1] + 4)], fill=255, width=int(9 * s)) for k in (-110, -30, 50)])
    whole = ImageChops.lighter(ImageChops.lighter(body, fins), ImageChops.lighter(gondola, ropes))
    over(im, shadow(ImageChops.multiply(whole, disc), 14, 0.7, 8, 14))
    over(im, fill(fins, lambda: lerp((150, 46, 36), (70, 18, 16), (yy - (cy - h)) / (2 * h))))
    over(im, fill(ropes, lambda: lerp((70, 52, 34), (70, 52, 34), 0 * yy)))
    # Ballon: rot mit Licht oben, Stoffbahnen, Glanzkante
    over(im, fill(body, lambda: lerp((236, 112, 86), (98, 24, 20), np.clip((yy - (cy - h)) / (2 * h), 0, 1) ** 0.9 * 0.9 + np.abs(xx - cx) / w * 0.25)))
    seams = mask(lambda d: [d.arc((cx - w * k, cy - h, cx + w * k, cy + h), 270 - 89, 270 + 89, fill=255, width=int(7 * s)) for k in (0.35, 0.7)] +
                 [d.arc((cx - w * k, cy - h, cx + w * k, cy + h), 90 - 89, 90 + 89, fill=255, width=int(7 * s)) for k in (0.35, 0.7)] +
                 [d.line([(cx, cy - h), (cx, cy + h)], fill=255, width=int(7 * s))])
    over(im, fill(ImageChops.multiply(seams, body), lambda: lerp((90, 22, 18), (90, 22, 18), 0 * yy)))
    band = mask(lambda d: d.rectangle((cx - w, cy + 10 * s, cx + w, cy + 34 * s), fill=255))
    over(im, fill(ImageChops.multiply(band, body), lambda: lerp((226, 176, 82), (130, 84, 24), (yy - cy) / (40 * s))))
    hi = mask(lambda d: d.ellipse((cx - w * 0.78, cy - h * 0.86, cx + w * 0.42, cy - h * 0.38), fill=255)).filter(ImageFilter.GaussianBlur(18 * s))
    hl = Image.new('RGBA', (N, N), (255, 214, 190, 0)); hl.putalpha(ImageChops.multiply(hi.point(lambda a: int(a * 0.55)), body))
    over(im, hl)
    # Gondel: Holz mit Fenstern
    over(im, fill(gondola, lambda: lerp((176, 126, 72), (92, 60, 30), (yy - gond_box[1]) / (gond_box[3] - gond_box[1]))))
    win = mask(lambda d: [d.rounded_rectangle((gond_box[0] + 26 * s + i * 52 * s, gond_box[1] + 18 * s, gond_box[0] + 54 * s + i * 52 * s, gond_box[1] + 44 * s), 6 * s, fill=255) for i in range(4)])
    over(im, fill(win, lambda: lerp((255, 214, 120), (232, 150, 52), (yy - gond_box[1]) / (60 * s))))
    # Propeller hinten an der Gondel
    prop = mask(lambda d: d.ellipse((gond_box[2] + 4 * s, gond_box[1] - 4 * s, gond_box[2] + 30 * s, gond_box[3] + 4 * s), fill=255))
    over(im, fill(prop, lambda: lerp((200, 200, 200), (110, 110, 120), (yy - gond_box[1]) / (90 * s))))

def ship(im, disc):
    s = N / 1024
    cx, cy = C - 10 * s, C + 70 * s
    hull_pts = [(cx - 300 * s, cy + 20 * s), (cx + 320 * s, cy + 0 * s), (cx + 270 * s, cy + 70 * s), (cx + 200 * s, cy + 150 * s), (cx - 200 * s, cy + 150 * s), (cx - 270 * s, cy + 80 * s)]
    hull = mask(lambda d: d.polygon(hull_pts, fill=255))
    stern = mask(lambda d: d.polygon([(cx - 300 * s, cy + 20 * s), (cx - 330 * s, cy - 50 * s), (cx - 190 * s, cy - 40 * s), (cx - 180 * s, cy + 30 * s)], fill=255))
    masts = [(cx - 70 * s, 400 * s, 125), (cx + 140 * s, 330 * s, 105)]
    mast_m = mask(lambda d: [d.rectangle((mx - 9 * s, cy - mh, mx + 9 * s, cy + 20 * s), fill=255) for mx, mh, _ in masts] +
                  [d.line([(cx + 320 * s, cy + 0 * s), (cx + 400 * s, cy - 70 * s)], fill=255, width=int(12 * s))])
    sails = Image.new('L', (N, N), 0)
    sd = ImageDraw.Draw(sails)
    for mx, mh, sw in masts:
        sw *= s; top = cy - mh + 30 * s
        for t0, t1, bow in ((0.0, 0.46, 26), (0.52, 0.95, 32)):
            y0, y1 = top + (mh - 60 * s) * t0, top + (mh - 60 * s) * t1
            sd.polygon([(mx - sw * 0.9, y0), (mx + sw * 0.9, y0), (mx + sw + bow * s * 0.4, y1), (mx - sw - bow * s * 0.4, y1)], fill=255)
            sd.ellipse((mx - sw - bow * s * 0.4, y1 - bow * s, mx + sw + bow * s * 0.4, y1 + bow * s), fill=255)
    jib = mask(lambda d: d.polygon([(cx + 150 * s, cy - 300 * s), (cx + 390 * s, cy - 60 * s), (cx + 170 * s, cy - 40 * s)], fill=255))
    sails = ImageChops.lighter(sails, jib)
    flags = mask(lambda d: [d.polygon([(mx, cy - mh - 8 * s), (mx + 80 * s, cy - mh + 8 * s), (mx, cy - mh + 26 * s)], fill=255) for mx, mh, _ in masts])
    waves = mask(lambda d: [d.arc((cx - 380 * s + i * 120 * s, cy + 130 * s, cx - 260 * s + i * 120 * s, cy + 190 * s), 200, 340, fill=255, width=int(14 * s)) for i in range(7)])
    whole = ImageChops.lighter(ImageChops.lighter(hull, stern), ImageChops.lighter(sails, mast_m))
    over(im, shadow(ImageChops.multiply(whole, disc), 14, 0.7, 8, 14))
    over(im, fill(ImageChops.multiply(waves, disc), lambda: lerp((120, 170, 220), (60, 100, 160), (yy - cy - 130 * s) / (60 * s))))
    over(im, fill(mast_m, lambda: lerp((110, 76, 40), (70, 46, 22), 0 * yy)))
    over(im, fill(sails, lambda: lerp((255, 250, 236), (200, 186, 160), (xx - (cx - 220 * s)) / (600 * s) * 0.6 + 0.0)))
    reef = mask(lambda d: [d.line([(mx - mw * s * 0.85, cy - mh + 30 * s + (mh - 60 * s) * 0.49), (mx + mw * s * 0.85, cy - mh + 30 * s + (mh - 60 * s) * 0.49)], fill=255, width=int(10 * s)) for mx, mh, mw in masts])
    over(im, fill(reef, lambda: lerp((150, 132, 104), (150, 132, 104), 0 * yy)))
    over(im, fill(flags, lambda: lerp((230, 70, 56), (150, 30, 26), 0.3 + 0 * yy)))
    over(im, fill(stern, lambda: lerp((190, 140, 86), (110, 72, 36), (yy - (cy - 50 * s)) / (90 * s))))
    over(im, fill(hull, lambda: lerp((206, 156, 96), (88, 56, 26), (yy - cy) / (150 * s))))
    trim = mask(lambda d: d.line([(cx - 290 * s, cy + 40 * s), (cx + 300 * s, cy + 22 * s)], fill=255, width=int(16 * s)))
    over(im, fill(ImageChops.multiply(trim, hull), lambda: lerp((246, 204, 116), (200, 150, 60), 0 * yy)))
    ports = mask(lambda d: [d.ellipse((cx - 150 * s + i * 95 * s, cy + 70 * s, cx - 120 * s + i * 95 * s, cy + 100 * s), fill=255) for i in range(4)])
    over(im, fill(ports, lambda: lerp((40, 26, 12), (40, 26, 12), 0 * yy)))

for name, motif in (('Zeppelin', zeppelin), ('Ship', ship)):
    im, disc = badge()
    motif(im, disc)
    im.resize((1024, 1024), Image.LANCZOS).save(f'{OUT}/Transport{name}.png')

bg = Image.open(f'{OUT}/mapbg.png').convert('RGBA').resize((400, 330))
sheet = Image.new('RGBA', (800, 330), (36, 32, 26, 255))
d = ImageDraw.Draw(sheet)
for i, name in enumerate(('Zeppelin', 'Ship')):
    big = Image.open(f'{OUT}/Transport{name}.png')
    x0 = i * 400
    sheet.alpha_composite(bg, (x0, 0))
    sheet.alpha_composite(big.resize((160, 160), Image.LANCZOS), (x0 + 20, 20))
    for j, px in enumerate((64, 40, 32, 24)):
        sheet.alpha_composite(big.resize((px, px), Image.LANCZOS), (x0 + 200 + [0, 80, 140, 190][j], 60))
    d.text((x0 + 10, 306), f'{name}: 160 / 64 / 40 / 32 / 24 px', fill=(255, 230, 160))
sheet.save(f'{OUT}/sheet2.png')
