'use strict';
// Nachher-Sprites als Canvas-Konzept nach standards/ART_BIBLE.md: jede Grafik liefert zwei Schichten im 256er Anker,
// base (BLEND: dunkle Silhouette, hält auf hellem Grund) und glow (ADD: Leuchten). compose() setzt sie wie WoW zusammen:
// Hintergrund, dann base mit source-over, dann glow mit "lighter" (= SetBlendMode("ADD")).
window.Art = (() => {
  const A = 256;           // Ankergröße wie CooldownTime_Core/UI/AuraSprites.lua ANCHOR_SIZE
  const C = A / 2;
  const RING = 92;         // Radius des Gestells
  const STEP_LIGHT = [0, 0.4, 0.55, 0.7, 0.85, 1];   // Leuchtstärke je Stufe (ART_BIBLE Abschnitt 4)
  const MOON_PHASE = [0, 0.2, 0.45, 0.7, 0.88, 1];   // beleuchteter Anteil des i-ten Monds
  const PULSE_SECONDS = 0.6;
  const BREATH_SECONDS = 2;

  const PAL = {
    lunar: { base: '#1b2340', energy: '#8fb4ff', core: '#eef3ff', metal: '#b8862b', metalDark: '#4a3310' },
    solar: { base: '#3a2210', energy: '#ffb347', core: '#fff2cf', metal: '#b8862b', metalDark: '#4a3310' },
    nature: { base: '#12301f', energy: '#3fbf7f', core: '#f0e6a0', metal: '#5b3f1c', metalDark: '#22160a' },
    lightning: { base: '#14243a', energy: '#5fc8ff', core: '#f2fbff', metal: '#b8862b', metalDark: '#4a3310' },
    fire: { base: '#3a1408', energy: '#ff7a2a', core: '#fff0c8', metal: '#b8862b', metalDark: '#4a3310', motif: 'flame' },
    frost: { base: '#12283a', energy: '#7fd4ff', core: '#f4fdff', metal: '#b8862b', metalDark: '#4a3310', motif: 'shard' },
    arcane: { base: '#2a1440', energy: '#c58aff', core: '#fbefff', metal: '#b8862b', metalDark: '#4a3310', motif: 'rune' },
    holy: { base: '#3a2c10', energy: '#ffd86b', core: '#fffbe8', metal: '#b8862b', metalDark: '#4a3310', motif: 'star' },
    shadow: { base: '#120a1c', energy: '#8a5cd6', core: '#e7dcff', metal: '#6b5a7a', metalDark: '#1e1426', motif: 'eye' },
    fel: { base: '#0f2a0a', energy: '#7cff3a', core: '#efffd8', metal: '#5b3f1c', metalDark: '#22160a', motif: 'flame' },
    blood: { base: '#2a080c', energy: '#e0333f', core: '#ffd8d8', metal: '#6b4a22', metalDark: '#2b0f0a', motif: 'drop' },
  };

  function rng(seed) {
    let a = seed >>> 0;
    return () => {
      a = (a + 0x6D2B79F5) | 0;
      let t = Math.imul(a ^ (a >>> 15), 1 | a);
      t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
      return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
    };
  }
  function canvas(w, h = w) {
    const c = document.createElement('canvas');
    c.width = w; c.height = h;
    return c;
  }
  function rgba(hex, a) {
    const n = parseInt(hex.slice(1), 16);
    return `rgba(${n >> 16},${(n >> 8) & 255},${n & 255},${a})`;
  }
  function polar(r, deg) {
    const t = (deg * Math.PI) / 180;
    return [C + r * Math.cos(t), C + r * Math.sin(t)];
  }

  // ------------------------------------------------------------ Hintergründe (Raid-Test)
  const bgCache = new Map();
  function background(kind, w, h) {
    const key = `${kind}:${w}x${h}`;
    if (bgCache.has(key)) return bgCache.get(key);
    const c = canvas(w, h);
    const g = c.getContext('2d');
    const r = rng(kind.length * 977);
    if (kind === 'dark') {
      g.fillStyle = '#0d0b09';
      g.fillRect(0, 0, w, h);
      for (let y = 0; y < h; y += 28) {
        const off = (y / 28) % 2 ? 0 : 22;
        for (let x = -off; x < w; x += 44) {
          const v = 24 + Math.floor(r() * 16);
          g.fillStyle = `rgb(${v + 6},${v + 2},${v - 4})`;
          g.fillRect(x + 1, y + 1, 42 + Math.floor(r() * 3), 26);
        }
      }
      const vg = g.createRadialGradient(w / 2, h / 2, Math.min(w, h) * 0.2, w / 2, h / 2, Math.max(w, h) * 0.7);
      vg.addColorStop(0, 'rgba(0,0,0,0)');
      vg.addColorStop(1, 'rgba(0,0,0,0.65)');
      g.fillStyle = vg;
      g.fillRect(0, 0, w, h);
    } else if (kind === 'light') {
      const lg = g.createLinearGradient(0, 0, w, h);
      lg.addColorStop(0, '#f6f3ec');
      lg.addColorStop(1, '#d5dee6');
      g.fillStyle = lg;
      g.fillRect(0, 0, w, h);
      for (let i = 0; i < 14; i++) {
        const x = r() * w, y = r() * h, rad = 30 + r() * 90;
        const rg = g.createRadialGradient(x, y, 0, x, y, rad);
        rg.addColorStop(0, 'rgba(255,250,225,0.9)');
        rg.addColorStop(1, 'rgba(255,250,225,0)');
        g.fillStyle = rg;
        g.fillRect(x - rad, y - rad, rad * 2, rad * 2);
      }
      g.strokeStyle = 'rgba(255,214,107,0.35)';
      g.lineWidth = 6;
      for (let i = 0; i < 6; i++) {
        g.beginPath();
        g.moveTo(w * 0.5, -20);
        g.lineTo(w * (0.1 + r() * 0.8), h + 20);
        g.stroke();
      }
    } else {
      g.fillStyle = '#1a0d14';
      g.fillRect(0, 0, w, h);
      const colors = ['#ff6a1a', '#ffd23a', '#a050ff', '#6cff3a', '#ff2a3a', '#ffffff', '#3ab0ff'];
      g.globalCompositeOperation = 'lighter';
      for (let i = 0; i < 26; i++) {
        const x = r() * w, y = r() * h, rad = 18 + r() * 80;
        const col = colors[i % colors.length];
        const rg = g.createRadialGradient(x, y, 0, x, y, rad);
        rg.addColorStop(0, rgba(col, 0.7));
        rg.addColorStop(1, rgba(col, 0));
        g.fillStyle = rg;
        g.fillRect(x - rad, y - rad, rad * 2, rad * 2);
      }
      g.lineWidth = 2;
      for (let i = 0; i < 18; i++) {
        g.strokeStyle = rgba(colors[(i * 3) % colors.length], 0.6);
        g.beginPath();
        let x = r() * w, y = r() * h;
        g.moveTo(x, y);
        for (let k = 0; k < 5; k++) { x += (r() - 0.5) * 60; y += (r() - 0.5) * 60; g.lineTo(x, y); }
        g.stroke();
      }
      g.globalCompositeOperation = 'source-over';
    }
    bgCache.set(key, c);
    return c;
  }

  // ------------------------------------------------------------ Mond
  // Mondphase: k = beleuchteter Anteil 0..1; waxing = Licht rechts (Lunar), sonst links (Solar)
  function moonPath(g, x, y, r, k, waxing) {
    const rx = r * Math.abs(1 - 2 * k);
    g.beginPath();
    if (waxing) {
      g.arc(x, y, r, -Math.PI / 2, Math.PI / 2, false);
      g.ellipse(x, y, rx, r, 0, Math.PI / 2, -Math.PI / 2, k < 0.5);
    } else {
      g.arc(x, y, r, -Math.PI / 2, Math.PI / 2, true);
      g.ellipse(x, y, rx, r, 0, Math.PI / 2, -Math.PI / 2, k >= 0.5);
    }
    g.closePath();
  }

  function drawMoon(base, glow, x, y, r, k, pal, light, waxing, seed) {
    // Basis: Scheibe mit Erdschein + Messingfassung
    base.fillStyle = pal.base;
    base.beginPath(); base.arc(x, y, r, 0, Math.PI * 2); base.fill();
    base.lineWidth = Math.max(2, r * 0.14);
    base.strokeStyle = pal.metalDark;
    base.stroke();
    if (k <= 0.02) {
      glow.strokeStyle = rgba(pal.energy, 0.35 * light);
      glow.lineWidth = 1.5;
      glow.beginPath(); glow.arc(x, y, r - 1, 0, Math.PI * 2); glow.stroke();
      return;
    }
    // Leuchten: beleuchteter Teil, Verlauf vom Rand zum Kern
    const rg = glow.createRadialGradient(x + (waxing ? r * 0.3 : -r * 0.3), y - r * 0.2, r * 0.1, x, y, r);
    rg.addColorStop(0, rgba(pal.core, 0.95 * light));
    rg.addColorStop(1, rgba(pal.energy, 0.8 * light));
    glow.save();
    moonPath(glow, x, y, r * 0.96, k, waxing);
    glow.fillStyle = rg;
    glow.fill();
    // Krater als Aussparung im Leuchten (Basis scheint durch)
    glow.globalCompositeOperation = 'destination-out';
    const rr = rng(seed);
    for (let i = 0; i < 4; i++) {
      const a = rr() * Math.PI * 2, d = rr() * r * 0.55;
      glow.fillStyle = 'rgba(0,0,0,0.45)';
      glow.beginPath(); glow.arc(x + Math.cos(a) * d, y + Math.sin(a) * d, r * (0.1 + rr() * 0.12), 0, Math.PI * 2); glow.fill();
    }
    glow.restore();
    // Hof
    const halo = glow.createRadialGradient(x, y, r * 0.8, x, y, r * 1.9);
    halo.addColorStop(0, rgba(pal.energy, 0.28 * light * k));
    halo.addColorStop(1, rgba(pal.energy, 0));
    glow.fillStyle = halo;
    glow.beginPath(); glow.arc(x, y, r * 1.9, 0, Math.PI * 2); glow.fill();
  }

  function drawAstrolabe(base, glow, pal, light, closed) {
    base.lineWidth = 11;
    base.strokeStyle = pal.metalDark;
    base.beginPath(); base.arc(C, C, RING, 0, Math.PI * 2); base.stroke();
    base.lineWidth = 6;
    base.strokeStyle = pal.metal;
    base.beginPath(); base.arc(C, C, RING, 0, Math.PI * 2); base.stroke();
    base.lineWidth = 1.5;
    base.strokeStyle = pal.metalDark;
    base.beginPath(); base.arc(C, C, RING - 8, 0, Math.PI * 2); base.stroke();
    for (let i = 0; i < 24; i++) {
      const major = i % 6 === 0;
      const [x1, y1] = polar(RING + 6, i * 15 - 90);
      const [x2, y2] = polar(RING + (major ? 14 : 10), i * 15 - 90);
      base.lineWidth = major ? 3 : 2;
      base.strokeStyle = major ? pal.metal : pal.metalDark;
      base.beginPath(); base.moveTo(x1, y1); base.lineTo(x2, y2); base.stroke();
    }
    if (closed) {
      glow.lineWidth = 4;
      glow.strokeStyle = rgba(pal.energy, 0.9 * light);
      glow.shadowColor = pal.energy;
      glow.shadowBlur = 14;
      glow.beginPath(); glow.arc(C, C, RING, 0, Math.PI * 2); glow.stroke();
      glow.shadowBlur = 0;
    }
  }

  // stacks 0..5, max bool; opts: eclipse 'lunar'|'solar', t Sekunden, astral 0..100|null, centerPhase 0..1|null
  function lunar(stacks, max, opts = {}) {
    const pal = opts.eclipse === 'solar' ? PAL.solar : PAL.lunar;
    const waxing = opts.eclipse !== 'solar';
    const t = opts.t || 0;
    const b = canvas(A), gl = canvas(A);
    const base = b.getContext('2d'), glow = gl.getContext('2d');
    let light = STEP_LIGHT[Math.min(stacks, 5)];
    if (stacks >= 4 && !max) light *= 0.9 + 0.1 * Math.sin((t * 2 * Math.PI) / BREATH_SECONDS);
    if (max) light = 0.8 + 0.2 * Math.sin((t * 2 * Math.PI) / PULSE_SECONDS);
    drawAstrolabe(base, glow, pal, light, max);
    // Stufe 4+: Verbindungsbogen zwischen den Monden
    if (stacks >= 4) {
      glow.lineWidth = 2;
      glow.strokeStyle = rgba(pal.energy, 0.55 * light);
      glow.beginPath(); glow.arc(C, C, RING, -Math.PI / 2, -Math.PI / 2 + ((stacks - 1) * 72 * Math.PI) / 180); glow.stroke();
    }
    for (let i = 0; i < 5; i++) {
      const [x, y] = polar(RING, -90 + i * 72);
      const on = i < stacks;
      if (!on) {
        base.fillStyle = rgba(pal.base, 0.85);
        base.beginPath(); base.arc(x, y, 14, 0, Math.PI * 2); base.fill();
        base.strokeStyle = pal.metalDark; base.lineWidth = 2; base.stroke();
        continue;
      }
      drawMoon(base, glow, x, y, 17, MOON_PHASE[i + 1], pal, light, waxing, 11 + i);
    }
    // Mitte
    const phase = max ? 1 : opts.centerPhase;
    if (phase != null) {
      drawMoon(base, glow, C, C, max ? 36 : 30, phase, pal, max ? light : Math.max(light, 0.55), waxing, 99);
    }
    if (max) {
      // Korona: Solar mit Strahlen, Lunar mit Sternfunken
      glow.save();
      glow.translate(C, C);
      const rays = opts.eclipse === 'solar' ? 16 : 8;
      for (let i = 0; i < rays; i++) {
        glow.rotate((Math.PI * 2) / rays);
        const len = opts.eclipse === 'solar' ? 22 + (i % 2) * 10 : 12;
        const lg = glow.createLinearGradient(40, 0, 40 + len, 0);
        lg.addColorStop(0, rgba(pal.core, 0.9 * light));
        lg.addColorStop(1, rgba(pal.energy, 0));
        glow.strokeStyle = lg;
        glow.lineWidth = opts.eclipse === 'solar' ? 3 : 2;
        glow.beginPath(); glow.moveTo(40, 0); glow.lineTo(40 + len, 0); glow.stroke();
      }
      glow.restore();
    }
    if (opts.astral != null) {
      base.lineWidth = 5; base.strokeStyle = pal.metalDark;
      base.beginPath(); base.arc(C, C, RING - 22, 0, Math.PI * 2); base.stroke();
      glow.lineWidth = 3; glow.strokeStyle = rgba(pal.energy, 0.95);
      glow.beginPath(); glow.arc(C, C, RING - 22, -Math.PI / 2, -Math.PI / 2 + (opts.astral / 100) * Math.PI * 2); glow.stroke();
    }
    return { base: b, glow: gl };
  }

  // ------------------------------------------------------------ Natur
  function leafPath(g, len, wide, lean) {
    g.beginPath();
    g.moveTo(0, 0);
    g.quadraticCurveTo(len * 0.35, -wide * (1 + lean), len, 0);
    g.quadraticCurveTo(len * 0.55, wide * (0.7 - lean), 0, 0);
    g.closePath();
  }

  function nature(stacks, max, opts = {}) {
    const pal = PAL.nature;
    const t = opts.t || 0;
    const b = canvas(A), gl = canvas(A);
    const base = b.getContext('2d'), glow = gl.getContext('2d');
    const grow = max ? 1 : stacks / 5;
    let light = STEP_LIGHT[Math.min(stacks, 5)];
    if (max) light = 0.8 + 0.2 * Math.sin((t * 2 * Math.PI) / PULSE_SECONDS);
    const r = rng(7);
    const wob = [];
    for (let i = 0; i <= 72; i++) wob.push(Math.sin(i * 0.9) * 3 + (r() - 0.5) * 2.5);
    const steps = Math.round(72 * grow);
    const pt = (i) => polar(RING + wob[i], -90 + i * 5);
    if (steps > 0) {
      // Stängel: Basis dick mit Verjüngung, Leuchten als feine Ader
      for (let i = 0; i < steps; i++) {
        const [x1, y1] = pt(i), [x2, y2] = pt(i + 1);
        const taper = 1 - (i / Math.max(steps, 1)) * 0.5;
        base.lineCap = 'round';
        base.strokeStyle = pal.metalDark; base.lineWidth = 8 * taper;
        base.beginPath(); base.moveTo(x1, y1); base.lineTo(x2, y2); base.stroke();
        base.strokeStyle = pal.base; base.lineWidth = 5 * taper;
        base.beginPath(); base.moveTo(x1, y1); base.lineTo(x2, y2); base.stroke();
        glow.strokeStyle = rgba(pal.energy, 0.75 * light); glow.lineWidth = 1.8 * taper;
        glow.beginPath(); glow.moveTo(x1, y1); glow.lineTo(x2, y2); glow.stroke();
      }
      // Blätter: alle 4 Schritte, abwechselnd außen/innen, asymmetrisch, leichtes Wiegen
      for (let i = 2; i < steps; i += 4) {
        const [x, y] = pt(i);
        const out = (i / 4) % 2 ? 1 : -1;
        const ang = ((-90 + i * 5) * Math.PI) / 180 + Math.PI / 2 + out * (0.9 + r() * 0.4);
        const sway = Math.sin(t * 2 + i) * 0.08;
        const len = 14 + r() * 7, wide = 6 + r() * 3, lean = (r() - 0.5) * 0.6;
        for (const g of [base, glow]) {
          g.save(); g.translate(x, y); g.rotate(ang + sway); leafPath(g, len, wide, lean);
          if (g === base) {
            g.fillStyle = pal.base; g.fill(); g.strokeStyle = pal.metalDark; g.lineWidth = 1.5; g.stroke();
          } else {
            const lg = g.createLinearGradient(0, 0, len, 0);
            lg.addColorStop(0, rgba(pal.energy, 0.15 * light));
            lg.addColorStop(1, rgba(pal.energy, 0.7 * light));
            g.fillStyle = lg; g.fill();
            g.fillStyle = rgba(pal.core, 0.9 * light);
            g.beginPath(); g.arc(len, 0, 1.8, 0, Math.PI * 2); g.fill();
          }
          g.restore();
        }
      }
    }
    // Stufe 4: Knospen, Stufe 5/Max: Blüten
    const flowerAt = (i, size) => {
      const [x, y] = pt(i);
      for (let p = 0; p < 5; p++) {
        const a = (p / 5) * Math.PI * 2 + i;
        base.save(); base.translate(x, y); base.rotate(a); leafPath(base, size, size * 0.45, 0.2);
        base.fillStyle = pal.metalDark; base.fill(); base.restore();
        glow.save(); glow.translate(x, y); glow.rotate(a); leafPath(glow, size, size * 0.45, 0.2);
        glow.fillStyle = rgba(pal.core, 0.55 * light); glow.fill(); glow.restore();
      }
      const halo = glow.createRadialGradient(x, y, 0, x, y, size * 1.6);
      halo.addColorStop(0, rgba(pal.core, 0.6 * light));
      halo.addColorStop(1, rgba(pal.core, 0));
      glow.fillStyle = halo; glow.beginPath(); glow.arc(x, y, size * 1.6, 0, Math.PI * 2); glow.fill();
    };
    if (stacks >= 4 || max) {
      for (const i of [12, 30, 48]) {
        if (i >= steps) continue;
        const [x, y] = pt(i);
        glow.fillStyle = rgba(pal.core, 0.85 * light);
        glow.beginPath(); glow.arc(x, y, 3, 0, Math.PI * 2); glow.fill();
      }
    }
    if (stacks >= 5 || max) flowerAt(Math.min(steps - 1, 58), 9);
    if (max) {
      for (const i of [0, 70, 2]) flowerAt(i, 11);
      // Sporen steigen
      const sr = rng(31);
      for (let i = 0; i < 26; i++) {
        const a = sr() * Math.PI * 2, speed = 18 + sr() * 30, ph = sr();
        const life = (t * 0.35 + ph) % 1;
        const d = RING - 20 + life * speed;
        const x = C + Math.cos(a) * d, y = C + Math.sin(a) * d - life * 24;
        glow.fillStyle = rgba(i % 3 ? pal.energy : pal.core, (1 - life) * 0.9);
        glow.beginPath(); glow.arc(x, y, 1.2 + sr() * 1.4, 0, Math.PI * 2); glow.fill();
      }
    }
    return { base: b, glow: gl };
  }

  // ------------------------------------------------------------ Blitz (Sturmkrone, für Shaman Time Forever)
  function lightning(stacks, max, opts = {}) {
    const pal = PAL.lightning;
    const t = opts.t || 0;
    const b = canvas(A), gl = canvas(A);
    const base = b.getContext('2d'), glow = gl.getContext('2d');
    let light = STEP_LIGHT[Math.min(stacks, 5)];
    if (max) light = 0.8 + 0.2 * Math.sin((t * 2 * Math.PI) / PULSE_SECONDS);
    drawAstrolabe(base, glow, pal, light, max);
    const r = rng(Math.floor(t * 12) + 3);
    for (let i = 0; i < stacks; i++) {
      const start = -90 + i * 72 - 26;
      const pts = [];
      for (let k = 0; k <= 8; k++) {
        const [x, y] = polar(RING + (k % 2 ? 9 : -9) * (0.6 + r() * 0.6), start + k * 6.5);
        pts.push([x, y]);
      }
      base.strokeStyle = pal.base; base.lineWidth = 7; base.lineJoin = 'round';
      base.beginPath(); pts.forEach(([x, y], k) => (k ? base.lineTo(x, y) : base.moveTo(x, y))); base.stroke();
      glow.strokeStyle = rgba(pal.energy, 0.9 * light); glow.lineWidth = 2.6;
      glow.shadowColor = pal.energy; glow.shadowBlur = 8;
      glow.beginPath(); pts.forEach(([x, y], k) => (k ? glow.lineTo(x, y) : glow.moveTo(x, y))); glow.stroke();
      glow.shadowBlur = 0;
      if (stacks >= 3) {
        glow.strokeStyle = rgba(pal.core, 0.8 * light); glow.lineWidth = 1;
        glow.beginPath(); pts.forEach(([x, y], k) => (k ? glow.lineTo(x, y) : glow.moveTo(x, y))); glow.stroke();
      }
    }
    if (max) {
      for (let i = 0; i < 12; i++) {
        const [x1, y1] = polar(RING + 8, i * 30 - 90);
        const [x2, y2] = polar(RING + 24 + (i % 2) * 8, i * 30 - 90);
        glow.strokeStyle = rgba(pal.core, 0.9 * light); glow.lineWidth = 2;
        glow.beginPath(); glow.moveTo(x1, y1); glow.lineTo(x2, y2); glow.stroke();
      }
    }
    return { base: b, glow: gl };
  }

  // ------------------------------------------------------------ Weitere Schadensarten: ein Motiv je Art auf dem Gestell
  function motifPath(g, kind, s) {
    g.beginPath();
    if (kind === 'flame') {
      g.moveTo(0, -s * 1.3); g.bezierCurveTo(s * 0.9, -s * 0.3, s * 0.8, s * 0.8, 0, s); g.bezierCurveTo(-s * 0.9, s * 0.7, -s * 0.5, -s * 0.2, 0, -s * 1.3);
    } else if (kind === 'shard') {
      g.moveTo(0, -s * 1.4); g.lineTo(s * 0.55, -s * 0.1); g.lineTo(0, s * 1.1); g.lineTo(-s * 0.45, 0);
    } else if (kind === 'star') {
      for (let i = 0; i < 10; i++) { const r = i % 2 ? s * 0.45 : s * 1.2, a = (i * Math.PI) / 5 - Math.PI / 2; g.lineTo(Math.cos(a) * r, Math.sin(a) * r); }
    } else if (kind === 'drop') {
      g.moveTo(0, -s * 1.2); g.quadraticCurveTo(s * 1.1, s * 0.3, 0, s); g.quadraticCurveTo(-s * 1.1, s * 0.3, 0, -s * 1.2);
    } else if (kind === 'eye') {
      g.moveTo(-s * 1.2, 0); g.quadraticCurveTo(0, -s * 1.1, s * 1.2, 0); g.quadraticCurveTo(0, s * 1.1, -s * 1.2, 0);
    } else {
      g.rect(-s * 0.7, -s * 0.7, s * 1.4, s * 1.4);
    }
    g.closePath();
  }

  function element(stacks, max, opts = {}) {
    const pal = PAL[opts.theme] || PAL.fire;
    const t = opts.t || 0;
    const b = canvas(A), gl = canvas(A);
    const base = b.getContext('2d'), glow = gl.getContext('2d');
    let light = STEP_LIGHT[Math.min(stacks, 5)];
    if (stacks >= 4 && !max) light *= 0.9 + 0.1 * Math.sin((t * 2 * Math.PI) / BREATH_SECONDS);
    if (max) light = 0.8 + 0.2 * Math.sin((t * 2 * Math.PI) / PULSE_SECONDS);
    drawAstrolabe(base, glow, pal, light, max);
    for (let i = 0; i < 5; i++) {
      const deg = -90 + i * 72;
      const [x, y] = polar(RING, deg);
      const on = i < stacks;
      const size = on ? 15 + i * 2 : 11;  // wächst mit der Stufe (ART_BIBLE 4: Form-Kanal)
      for (const g of [base, glow]) {
        g.save(); g.translate(x, y); g.rotate(((deg + 90) * Math.PI) / 180);
        if (pal.motif === 'rune') g.rotate(Math.PI / 4);
        motifPath(g, pal.motif, size);
        if (g === base) {
          g.fillStyle = on ? pal.base : rgba(pal.base, 0.6); g.fill();
          g.strokeStyle = pal.metalDark; g.lineWidth = 2.5; g.stroke();
        } else if (on) {
          const rg = g.createRadialGradient(0, 0, 0, 0, 0, size * 1.3);
          rg.addColorStop(0, rgba(i >= 2 ? pal.core : pal.energy, 0.95 * light));
          rg.addColorStop(1, rgba(pal.energy, 0.55 * light));
          g.fillStyle = rg; g.fill();
          g.shadowColor = pal.energy; g.shadowBlur = 10 * light; g.strokeStyle = rgba(pal.energy, 0.8 * light); g.lineWidth = 1.5; g.stroke();
        }
        g.restore();
      }
    }
    if (max) {
      base.save(); base.translate(C, C); motifPath(base, pal.motif, 30); base.fillStyle = pal.base; base.fill(); base.strokeStyle = pal.metalDark; base.lineWidth = 3; base.stroke(); base.restore();
      glow.save(); glow.translate(C, C); motifPath(glow, pal.motif, 28);
      const rg = glow.createRadialGradient(0, 0, 0, 0, 0, 40);
      rg.addColorStop(0, rgba(pal.core, light)); rg.addColorStop(1, rgba(pal.energy, 0.4 * light));
      glow.fillStyle = rg; glow.shadowColor = pal.energy; glow.shadowBlur = 24; glow.fill(); glow.restore();
    }
    return { base: b, glow: gl };
  }

  // ------------------------------------------------------------ Blizzard-Referenz (Schema, keine Blizzard-Grafik)
  function blizzardRef(stacks, max, opts = {}) {
    const t = opts.t || 0;
    const b = canvas(A), gl = canvas(A);
    const base = b.getContext('2d'), glow = gl.getContext('2d');
    const s = 64, x = C - s / 2, y = C - s / 2;
    base.fillStyle = '#000'; base.fillRect(x - 2, y - 2, s + 4, s + 4);
    const ig = base.createLinearGradient(x, y, x + s, y + s);
    ig.addColorStop(0, '#2b3f7a'); ig.addColorStop(1, '#0d1430');
    base.fillStyle = ig; base.fillRect(x, y, s, s);
    base.strokeStyle = '#9db4ff'; base.lineWidth = 3;
    base.beginPath(); base.arc(C, C, 18, 0.3, Math.PI * 1.7); base.stroke();
    base.beginPath(); base.arc(C, C, 9, 2, Math.PI * 2.6); base.stroke();
    if (stacks > 0) {
      base.font = 'bold 20px Arial, sans-serif';
      base.textAlign = 'right'; base.textBaseline = 'bottom';
      base.lineWidth = 4; base.strokeStyle = '#000';
      base.strokeText(String(stacks), x + s - 3, y + s - 1);
      base.fillStyle = '#fff'; base.fillText(String(stacks), x + s - 3, y + s - 1);
    } else {
      base.fillStyle = 'rgba(0,0,0,0.55)'; base.fillRect(x, y, s, s);
    }
    if (max) {
      // Spell-Alert-Schema: laufender Rand + seitliche Bögen
      glow.strokeStyle = 'rgba(255,220,90,0.95)'; glow.lineWidth = 4;
      glow.setLineDash([8, 6]); glow.lineDashOffset = -t * 40;
      glow.strokeRect(x - 6, y - 6, s + 12, s + 12);
      glow.setLineDash([]);
      for (const side of [-1, 1]) {
        const cx = C + side * 88;
        const lg = glow.createLinearGradient(cx - 20, 0, cx + 20, 0);
        lg.addColorStop(0, 'rgba(255,200,80,0)'); lg.addColorStop(0.5, 'rgba(255,200,80,0.7)'); lg.addColorStop(1, 'rgba(255,200,80,0)');
        glow.strokeStyle = lg; glow.lineWidth = 14;
        glow.beginPath(); glow.ellipse(cx, C, 18, 78, 0, side < 0 ? Math.PI * 0.5 : -Math.PI * 0.5, side < 0 ? Math.PI * 1.5 : Math.PI * 0.5); glow.stroke();
      }
    }
    return { base: b, glow: gl };
  }

  // ------------------------------------------------------------ Zusammensetzen
  // layer: 'combined' | 'base' | 'glow'; silhouette: bool
  function compose(target, sprite, { bg = 'dark', layer = 'combined', silhouette = false, size = 256 } = {}) {
    target.width = size; target.height = size;
    const g = target.getContext('2d');
    if (silhouette) {
      silhouettePlates(g, sprite, size);
      return;
    }
    g.drawImage(background(bg, size, size), 0, 0);
    if (layer !== 'glow') g.drawImage(sprite.base, 0, 0, size, size);
    if (layer !== 'base') {
      g.globalCompositeOperation = 'lighter';
      g.drawImage(sprite.glow, 0, 0, size, size);
      g.globalCompositeOperation = 'source-over';
    }
  }

  function mask(sprite, color, size) {
    const m = canvas(size);
    const g = m.getContext('2d');
    g.drawImage(sprite.base, 0, 0, size, size);
    g.drawImage(sprite.glow, 0, 0, size, size);
    const img = g.getImageData(0, 0, size, size);
    const [r, gr, bl] = color;
    for (let i = 0; i < img.data.length; i += 4) {
      const on = img.data[i + 3] > 40;
      img.data[i] = r; img.data[i + 1] = gr; img.data[i + 2] = bl; img.data[i + 3] = on ? 255 : 0;
    }
    g.putImageData(img, 0, 0);
    return m;
  }

  // Silhouette-Test (ART_BIBLE 5): links schwarz auf hell, rechts weiß auf dunkel, je in Vollgröße und 48 px
  function silhouettePlates(g, sprite, size) {
    g.fillStyle = '#e8e4da'; g.fillRect(0, 0, size / 2, size);
    g.fillStyle = '#101014'; g.fillRect(size / 2, 0, size / 2, size);
    const half = size / 2 - 8;
    g.drawImage(mask(sprite, [0, 0, 0], half), 4, (size - half) / 2 - 20, half, half);
    g.drawImage(mask(sprite, [255, 255, 255], half), size / 2 + 4, (size - half) / 2 - 20, half, half);
    const t48 = 48 * (size / 256);
    g.drawImage(mask(sprite, [0, 0, 0], 48), size / 4 - t48 / 2, size - t48 - 6, t48, t48);
    g.drawImage(mask(sprite, [255, 255, 255], 48), (size * 3) / 4 - t48 / 2, size - t48 - 6, t48, t48);
  }

  // ------------------------------------------------------------ FlipBook (4 x 4, 128er Kacheln, 2 px Gutter)
  function flipbook(drawFrame, cols = 4, rows = 4, cell = 128, gutter = 2) {
    const sheet = canvas(cols * cell, rows * cell);
    const g = sheet.getContext('2d');
    const frames = cols * rows;
    for (let i = 0; i < frames; i++) {
      const sprite = drawFrame(i / frames);
      const x = (i % cols) * cell + gutter, y = Math.floor(i / cols) * cell + gutter;
      g.drawImage(sprite.base, x, y, cell - 2 * gutter, cell - 2 * gutter);
      g.globalCompositeOperation = 'lighter';
      g.drawImage(sprite.glow, x, y, cell - 2 * gutter, cell - 2 * gutter);
      g.globalCompositeOperation = 'source-over';
    }
    return { sheet, cols, rows, cell, gutter, frames };
  }

  function gridOverlay(g, fb, scale = 1) {
    g.save();
    g.strokeStyle = 'rgba(255,80,80,0.9)'; g.lineWidth = 1;
    for (let c = 0; c <= fb.cols; c++) { g.beginPath(); g.moveTo(c * fb.cell * scale + 0.5, 0); g.lineTo(c * fb.cell * scale + 0.5, fb.rows * fb.cell * scale); g.stroke(); }
    for (let r = 0; r <= fb.rows; r++) { g.beginPath(); g.moveTo(0, r * fb.cell * scale + 0.5); g.lineTo(fb.cols * fb.cell * scale, r * fb.cell * scale + 0.5); g.stroke(); }
    g.strokeStyle = 'rgba(255,209,0,0.7)'; g.setLineDash([3, 3]);
    for (let i = 0; i < fb.frames; i++) {
      const x = (i % fb.cols) * fb.cell + fb.gutter, y = Math.floor(i / fb.cols) * fb.cell + fb.gutter;
      g.strokeRect(x * scale + 0.5, y * scale + 0.5, (fb.cell - 2 * fb.gutter) * scale, (fb.cell - 2 * fb.gutter) * scale);
    }
    g.restore();
  }

  return { A, PAL, background, lunar, nature, lightning, element, blizzardRef, compose, flipbook, gridOverlay, canvas };
})();
