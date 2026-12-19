# Clickdummy: Stapel-Aura-Bilder (Cooldown Time) als Sprite-Sheets nach project/auras/<Art>.png.
# Aufruf aus dem Repo-Hauptordner: python docs/clickdummy/gen/auras.py
# Raster je Art: Spalte = Stufe 0..4 (1..5), 5 = Max; Zeile = (Stil-1)*8 + Form (Reihenfolge SHAPES); Blitz hat 10 Stile
# (6..10 klassisch, ohne Säulen-Formen: ihre Zellen bleiben leer). Zelle 128 px = der
# 256er Anker halbiert, Bild schon an seiner Lage (spiegelbare Formen mit beiden Armen) wie in UI/AuraSprites.lua.
import re, os
from PIL import Image
root = 'CooldownTime_Core'
CELL, ANCHOR, PAD = 128, 256, 128
SHAPES = ['Ring', 'Capsule', 'Top', 'Sides', 'RingLayers', 'CapsuleLayers', 'TopLayers', 'SideLayers']
MAXSHAPE = {'RingLayers': 'Ring', 'CapsuleLayers': 'Capsule', 'TopLayers': 'Top', 'SideLayers': 'Sides'}
lua = open(os.path.join(root, 'UI/AuraStyleData.lua'), encoding='utf-8').read()
mirrored = {m.group(1): m.group(2) == 'true' for m in re.finditer(r'^\s{4}(\w+) = (true|false),', lua, re.M)}
pieces, theme, style = {}, None, 0
for line in lua.split('\n'):
    m = re.match(r'^    (\w+) = \{$', line)
    if m and m.group(1) not in mirrored and m.group(1) not in ('mirrored', 'maxShape'):
        theme, style = m.group(1), 0; pieces[theme] = []; continue
    if theme and line == '      {': pieces[theme].append({}); continue
    m = re.match(r'^        (\w+) = \{ (.*) \},$', line)
    if theme and m:
        nums = [tuple(map(int, g)) for g in re.findall(r'\{(-?\d+),(-?\d+),(\d+),(\d+)\}', m.group(2))]
        pieces[theme][-1][m.group(1)] = nums
out = 'docs/clickdummy/project/auras'
os.makedirs(out, exist_ok=True)
for theme, styles in pieces.items():
    assert len(styles) in (5, 10), theme
    sheet = Image.new('RGBA', (CELL * 6, CELL * 8 * len(styles)))
    for si, shapes in enumerate(styles):
        for hi, shape in enumerate(SHAPES):
            if shape not in shapes: continue  # klassische Stile ohne Säulen
            for step in range(6):
                if step == 5 and shape in MAXSHAPE: continue  # Max der Schicht-Formen: Zelle der Grundform
                name = '%s_%s' % (si + 1, shape) + '_' + ('Max' if step == 5 else str(step + 1))
                x, y, w, h = shapes[shape][step]
                im = Image.open(os.path.join(root, 'Media/Auras', theme, name + '.tga')).convert('RGBA').resize((w, h), Image.LANCZOS)
                cv = Image.new('RGBA', (ANCHOR + 2 * PAD, ANCHOR + 2 * PAD))
                cv.alpha_composite(im, (x + PAD, y + PAD))
                if mirrored[shape]:
                    cv.alpha_composite(im.transpose(Image.FLIP_LEFT_RIGHT), (ANCHOR - x - w + PAD, y + PAD))
                cell = cv.crop((PAD, PAD, PAD + ANCHOR, PAD + ANCHOR)).resize((CELL, CELL), Image.LANCZOS)
                sheet.paste(cell, (step * CELL, (si * 8 + hi) * CELL))
    sheet.save(os.path.join(out, theme + '.png'), optimize=True)
    print(theme, os.path.getsize(os.path.join(out, theme + '.png')) // 1024, 'KB')
