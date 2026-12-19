# Art Bible der Level-Time-Suite

Gilt für jedes Sprite, jede Aura und jedes Symbol in Level Time, Level Time Core, Battle Time, Cooldown Time (Core und Klassen-Addons wie Shaman Time Forever), Stream Goal und jedes künftige Addon der Suite. UI-Regeln stehen in `docs/clickdummy/DESIGN.md` und `UI_DESIGN_SYSTEM.md`; dieses Dokument regelt nur Bildsprache.

## 1. Visuelle DNA

Die Suite sieht aus wie ein Werkzeug aus Azeroth, nicht wie ein Web-Dashboard:

- **Geschmiedet, nicht gerendert.** Formen haben Gewicht: Messingringe, gravierte Skalen, geschnittenes Leder, Ranken mit Dornen. Keine perfekten Vektorkreise ohne Unterbrechung.
- **Zwei Schichten, immer.** Jede HUD-Grafik besteht aus einer dunklen Basis (`BLEND`, hält auf hellem Boden) und einer Leuchtschicht (`ADD`, trägt Energie auf dunklem Boden). Reine `ADD`-Grafiken verschwinden auf Schnee, Heiligem Licht und weißen Boss-Flächen.
- **Asymmetrie mit Absicht.** Organisches (Natur, Blut, Fel) ist nie spiegelsymmetrisch; Arkanes und Mondhaftes darf symmetrisch sein, braucht aber eine gravierte Unterbrechung (Skala, Rune, Kerbe).
- **Licht kommt von innen.** Glow liegt hinter oder in der Form, nie als gleichmäßiger Weichzeichner-Halo um alles.
- **Ein Gold.** Rahmen und Metall nutzen den Suite-Goldton aus DESIGN.md (`#ffd100` für UI, `#b8862b` als dunkles Messing in Sprites). Keine zweite Rahmenfarbe pro Addon.

## 2. Paletten (Hex)

Jede Schadensart hat genau drei Töne: **Basis** (BLEND, dunkel, Silhouette), **Energie** (ADD, Hauptfarbe), **Kern** (ADD, fast weiß, nur ab Stufe 3 und bei Max).

| Art | Basis | Energie | Kern | Stimmung |
|---|---|---|---|---|
| Lunar (Mond) | `#1b2340` | `#8fb4ff` | `#eef3ff` | kühles Silberblau, Astrolabium |
| Solar (Gegenpol Mond) | `#3a2210` | `#ffb347` | `#fff2cf` | Bernstein, Sonnenkorona |
| Natur | `#12301f` | `#3fbf7f` | `#f0e6a0` | Smaragd mit Gold-Biolumineszenz |
| Blitz | `#14243a` | `#5fc8ff` | `#f2fbff` | kalt, zackig |
| Feuer | `#3a1408` | `#ff7a2a` | `#fff0c8` | |
| Frost | `#12283a` | `#7fd4ff` | `#f4fdff` | |
| Arkan | `#2a1440` | `#c58aff` | `#fbefff` | |
| Heilig | `#3a2c10` | `#ffd86b` | `#fffbe8` | Basis bleibt dunkel, sonst auf hellem Boden unsichtbar |
| Schatten | `#120a1c` | `#8a5cd6` | `#e7dcff` | |
| Fel | `#0f2a0a` | `#7cff3a` | `#efffd8` | einzige Art mit Neongrün; Natur nie |
| Blut | `#2a080c` | `#e0333f` | `#ffd8d8` | |

Sättigung der Energie-Töne: HSL-Sättigung höchstens 85 %, Helligkeit 55 bis 70 %. Keine reinen RGB-Primärfarben, kein Neon-Cyan oder Neon-Lila außerhalb von Blitz und Arkan.

## 3. Klassenfantasie

### Mond / Mondkin (Lunar + Solar)

- Monde sind **Monde**: Phasen mit echter Terminator-Kurve (Schattenellipse, nicht Schraffur), Krater als 2 bis 4 dunkle Flecken in der Basis, Erdschein auf der Nachtseite (Basis-Ton mit 30 % Deckung).
- Phasenfolge für Stapel: Neumond (Kontur) → Sichel → Halbmond → zunehmend → Vollmond. Bei weniger als 5 Stapeln werden Phasen übersprungen, nie gestreckt.
- Gestell: gravierter Astrolabium-Ring (Messing-Basis, 24 Teilstriche, 4 Hauptmarken). Die Monde sitzen auf dem Ring, nicht frei schwebend.
- Lunar vs. Solar: Lunar = Silberblau, Sichel öffnet nach rechts; Solar = Bernstein mit Korona-Strahlen, Sichel öffnet nach links. Wechsel (Eclipse) dreht die Farbtemperatur des ganzen Rings in 0,25 s.
- **Verboten:** lila/blaue Energiekugeln, Monde mit horizontaler Linien-Füllung (Ist-Zustand `tools/artwork/aura_styles_lunar.go:40`), Monde unter 16 px Radius im 256er Anker.

### Natur

- Ranken wachsen: Stufe 1 Spross, 2 erstes Blattpaar, 3 Ranke umschließt ein Viertel, 4 Knospen, 5 Blüte, Max Ring schließt sich und Sporen steigen.
- Blätter sind asymmetrisch (zwei Bézier-Kurven mit verschiedener Wölbung), Mittelrippe in der Basis, Biolumineszenz nur an Blattspitzen und Knospen (Kern-Ton Gold).
- **Verboten:** Neongrün (`#00ff00`-Nähe), Clip-Art-Blätter mit identischer Form, grüne Kleckse ohne Silhouette (Ist-Zustand `aura_styles_nature.go`, Stil 1 "Ranke").

### Weitere Klassen / Specs

Neue Klassen-Addons (Muster: `ShamanTimeForever/`) wählen eine bestehende Schadensart oder fügen eine neue Zeile in Abschnitt 2 hinzu (drei Töne, Begründung). Jede neue Art braucht: ein ikonisches Motiv (Mond, Ranke, Flamme, Kristall, ...), eine Basis-Silhouette, die bei 48 px allein erkennbar ist, und eine Max-Signatur (Abschnitt 4).

## 4. Stapel-Eskalations-Grammatik (1 bis Max)

Jeder Stapel ändert **genau zwei** Kanäle; Max ändert **alle vier**. Kanäle: Form (F), Farbtemperatur (T), Leuchtstärke (L), Bewegung (B).

| Stufe | F | T | L | B |
|---|---|---|---|---|
| 1 | erstes Motiv auf dem Ring | Energie-Ton | 40 % | ruhig |
| 2 | zweites Motiv | Energie-Ton | 55 % | ruhig |
| 3 | drittes Motiv, Kern-Ton erscheint | +10 % zum Kern | 70 % | ruhig |
| 4 | viertes Motiv, Verbindungslinien | +20 % zum Kern | 85 % | langsames Atmen (2 s) |
| 5 / Max | Ring geschlossen, Signatur-Form (Vollmond + Korona, Blütenkrone, ...) | Kern dominiert | 100 % + Flare | Puls 0,6 s, **dauerhaft**, solange Max gilt |

Regeln:

- **Max ist das deutlichste Bild.** Heute legt Lua bei vollen Stapeln ein Max-Bild über die Stufen 1–5 (`CooldownTime_Core/Assist/StackAuras.lua:93-101`). Gemessen (Ring, Komposit Stufe 1–5 mit/ohne Max, ADD-Summe): +4 % bis +103 % Licht je nach Stil, in 3 von 20 Stilen höchstens +10 % (Mond-Stil 2 +4 %, Natur-Stil 5 +5 %, Natur-Stil 1 +10 %). Ursache: Max-Bögen mit Intensität 0,1 (`tools/artwork/aura_styles_lunar.go:49-54`, `aura_styles_nature.go:53-58`). Regel: das Max-Bild bringt ein neues Formelement und genug Licht oder leuchtende Fläche, geprüft von `TestAuraMaxAddsLight` in `tools/artwork/aura_test.go` (+35 %, Seiten +25 %, Schichtformen +5 %, weil dort schon fünf Ringe liegen). Kein breites Band: Max muss das Motiv zeigen, nicht überstrahlen.
- Max-Puls: heute 3 Durchgänge à 1,8 s, danach ruhig (`CooldownTime_Core/UI/AlertEffects.lua:14-16`). Vorschlag: Puls läuft, solange Max gilt (Einstellung, abschaltbar).
- Die Zahl der Stapel ist **zusätzlich** als Ziffer verfügbar (Blizzard-Gewohnheit), aber nie der einzige Träger.
- Peripher lesbar in unter 150 ms: zwischen benachbarten Stufen mindestens 15 % Unterschied in Luminanz oder ein neues Formelement.

## 5. Silhouette-Regeln

- Test bei 48 x 48 px, schwarz auf `#e8e4da` und weiß auf `#101014`: Motiv (Mond, Ranke, Flamme) und Stufe müssen ohne Farbe erkennbar sein.
- Mindeststrich im 256er Anker: 3 px (Basis), 2 px (Leuchten). Darunter flimmert es bei UI-Scale 0,64.
- Keine Form darf am Bildrand anliegen (Validator `EDGE_CLIPPED`).

## 6. Verbotene Muster (Slop)

- Ringe, Kapseln und Bögen aus gleichmäßigen Glow-Strichen ohne Motiv.
- Radialer Standard-Glow als einziges Gestaltungsmittel.
- Weiße Zahl auf blassem Icon als einziges Stapel-Signal.
- Neon-Cyan/Lila ohne Bezug zur Schadensart; Glassmorphism; Emojis in HUD-Grafiken.
- Unterschiedliche Strichstärken für dieselbe Formfamilie zwischen Addons.
- Text in Bildern (Lokalisierung, DESIGN.md).

## 7. Herkunft

Sprites entstehen entweder prozedural (`tools/artwork`, Go, `make artwork`) oder als gemalter Master (`tools/sprites/` + `ux-audit-clickdummy-wow/pipeline/masters/<Addon>/`). Beide laufen vor dem Commit durch `build_sprites.py validate --strict`.
