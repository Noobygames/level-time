'use strict';
// Clickdummy-Logik: Zustand, drei Tabs, Inspektor. Daten: data.js (generiert), audit-data.js, Kunst: art.js.
(() => {
  const $ = (sel, root = document) => root.querySelector(sel);
  const h = (tag, attrs = {}, ...kids) => {
    const el = document.createElement(tag);
    for (const [k, v] of Object.entries(attrs)) {
      if (v == null || v === false) continue;
      if (k === 'class') el.className = v;
      else if (k === 'text') el.textContent = v;
      else if (k.startsWith('on')) el.addEventListener(k.slice(2), v);
      else el.setAttribute(k, v === true ? '' : v);
    }
    for (const kid of kids.flat(Infinity)) if (kid != null && kid !== false) el.append(kid.nodeType ? kid : document.createTextNode(kid));
    return el;
  };

  const SHOT = 'assets-before/screenshots/';
  const AURA_BEFORE = 'assets-before/CooldownTime_Core/Auras/';
  const THEMES = ['Lunar', 'Nature', 'Lightning', 'Arcane', 'Fire', 'Frost', 'Holy', 'Shadow', 'Fel', 'Blood'];
  const THEME_DE = { Lunar: 'Mond', Nature: 'Natur', Lightning: 'Blitz', Arcane: 'Arkan', Fire: 'Feuer', Frost: 'Frost', Holy: 'Heilig', Shadow: 'Schatten', Fel: 'Fel', Blood: 'Blut' };
  const AFTER_FOR = { Lunar: 'lunar', Nature: 'nature', Lightning: 'lightning' };
  // Nachher-Sprite je Schadensart: eigene Zeichner für Mond/Natur/Blitz, sonst Motiv-Gestell (Art.element)
  const afterSprite = (theme, n, t) => (AFTER_FOR[theme] ? window.Art[AFTER_FOR[theme]](n, n >= MAX_STACKS, { t }) : window.Art.element(n, n >= MAX_STACKS, { t, theme: theme.toLowerCase() }));
  const MAX_STACKS = 5;
  const FLASH_MS = 150;

  const state = {
    addon: 'suite', mode: 'split', tab: 'menus', pins: false,
    hud: { bg: 'dark', scale: 1, sil: false, layer: 'combined', grid: false },
    moon: { astral: 40, eclipse: 'lunar', phase: 0.25 },
    stack: { n: 3, theme: 'Lunar', style: 1 },
    flash: { variant: 'after', answer: null, stats: { before: [0, 0], blizz: [0, 0], after: [0, 0] } },
    menu: {},  // je Addon: { page, query, values: {key: value}, open: {sectionKey: bool} }
  };
  const animated = new Set();  // Canvas-Zeichner, die pro Frame laufen

  const addonById = (id) => window.ADDONS.find((a) => a.id === id);
  // Rückmeldung für Knöpfe, die im Spiel ein anderes Fenster öffnen würden
  function notify(text) { const s = $('#status'); s.textContent = text; s.hidden = false; clearTimeout(notify.timer); notify.timer = setTimeout(() => { s.hidden = true; }, 3500); }
  const sum = (arr) => arr.reduce((s, v) => s + (v ?? 0), 0);
  const applicable = (arr) => arr.filter((v) => v != null).length;
  const norm40 = (arr) => Math.round((sum(arr) / (applicable(arr) * 5)) * 40);

  // ------------------------------------------------------------ Kopf
  function buildChrome() {
    const pick = $('#addon');
    pick.append(h('option', { value: 'suite', text: 'Alle Addons (Suite-Konsistenz-Board)' }));
    for (const a of window.ADDONS) pick.append(h('option', { value: a.id, text: `${a.name} · ${a.toc}` }));
    pick.value = state.addon;
    pick.addEventListener('change', () => { state.addon = pick.value; render(); });
    for (const b of document.querySelectorAll('#mode button')) {
      b.addEventListener('click', () => { state.mode = b.dataset.mode; render(); });
    }
    $('#pins').addEventListener('change', (e) => { state.pins = e.target.checked; document.body.classList.toggle('show-pins', state.pins); });
    for (const b of document.querySelectorAll('.tabs button')) {
      b.addEventListener('click', () => { state.tab = b.dataset.tab; render(); });
    }
  }

  function syncChrome() {
    for (const b of document.querySelectorAll('#mode button')) b.setAttribute('aria-pressed', String(b.dataset.mode === state.mode));
    for (const b of document.querySelectorAll('.tabs button')) b.setAttribute('aria-selected', String(b.dataset.tab === state.tab));
  }

  // ------------------------------------------------------------ Hotspots
  function pin(n, x, y, p) {
    return h('span', { class: 'pin', style: `left:${x}%;top:${y}%`, tabindex: 0, role: 'note', 'aria-label': `Hotspot ${n}: ${p.tag}` }, String(n),
      h('span', { class: 'pin-tip' }, h('b', { text: `[${p.tag}] ` }), p.text, h('br'), h('code', { text: p.file })));
  }
  function pinList(list) {
    return h('ol', { class: 'pin-list' }, list.map((p, i) => h('li', {}, h('span', { class: 'num', text: String(i + 1) }),
      h('span', {}, h('span', { class: 'tag', text: `[${p.tag}] ` }), p.text, ' ', h('code', { text: p.file })))));
  }
  function screenshot(name, ext, alt, caption) {
    const list = window.SHOT_PINS[name] || [];
    return h('figure', { style: 'margin:0' },
      h('div', { class: 'shot hot-host' }, h('img', { src: SHOT + name + ext, alt, loading: 'lazy' }), list.map((p, i) => pin(i + 1, p.x, p.y, p))),
      h('figcaption', { class: 'caption note', text: caption }), pinList(list));
  }

  // ------------------------------------------------------------ Tab 1: Menüs
  function pagesFor(id) {
    const lt = window.OPTIONS_DATA;
    if (id === 'LevelTimer' || id === 'LevelTimer_Core') return lt.filter((t) => t.label !== 'Battle Time');
    if (id === 'BattleTime') {
      const bt = lt.find((t) => t.label === 'Battle Time');
      // Vorschlag: eine Seite mit 35 Controls in vier Seiten gliedern (nach Thema der Labels)
      return [{ label: 'Battle Time', subs: bt.subs.map((s) => ({ ...s, label: s.label || 'Schlachtfeld' })) }];
    }
    if (id === 'CooldownTime_Core' || id === 'ShamanTimeForever') return window.CT_PAGES;
    if (id === 'StreamGoal') return window.SG_PAGES;
    return null;
  }

  function menuState(id) {
    if (!state.menu[id]) state.menu[id] = { page: id === 'ShamanTimeForever' ? 'Schamane' : null, query: '', values: {}, open: {} };
    return state.menu[id];
  }

  // Vorher: Nachbau des aktuellen Fensters (alle Optionen sichtbar, wie mit „Alle Optionen“ an)
  function beforeMenu(id) {
    if (id === 'CooldownTime_Core') {
      return screenshot('settings-auras', '.png', 'Einstellungsfenster, Reiter Cooldown Time / Auren, im Spiel', 'Spiel-Screenshot (curseforge/shamantimeforever/images/settings-auras.png): Reiter „Shaman Time Forever“, Seite Auren.');
    }
    if (id === 'ShamanTimeForever') {
      return h('div', { class: 'split' },
        screenshot('settings-auras', '.png', 'Einstellungsseite der Maelstrom-Aura im Spiel', 'Spiel-Screenshot: eigener Reiter „Shaman Time Forever“ zwischen Battle Time und Cooldown Time.'),
        screenshot('maelstrom-5-stacks', '.jpg', 'Maelstrom-Stapel-Aura mit 5 Stapeln im Dungeon', 'Spiel-Screenshot: Blitz-Ring bei 5 Stapeln.'));
    }
    if (id === 'BattleTime') {
      return h('div', { class: 'split' },
        screenshot('score', '.png', 'Battle-Time-Übersicht im Alteractal', 'Spiel-Screenshot (curseforge/battletime/screenshots/score.png).'),
        oldWindow('BattleTime'));
    }
    if (id === 'StreamGoal') {
      return h('div', { class: 'split' },
        screenshot('goal-bingo', '.png', 'Bingo-Schein von Stream Goal im Spiel', 'Spiel-Screenshot (curseforge/screenshots/goal-bingo.png).'),
        oldWindow('StreamGoal'));
    }
    if (pagesFor(id)) return oldWindow(id);
    return noUi(id);
  }

  function noUi(id) {
    const a = addonById(id);
    return h('div', { class: 'card' }, h('h2', { text: a.name }),
      h('p', { text: `Keine eigene Oberfläche: ${a.menus}.` }),
      h('p', { class: 'muted', text: a.framework }),
      h('p', { class: 'note', text: 'Kategorien ohne Oberfläche werden nicht bewertet (n/a). Gezeigt wird, was die Shell für dieses Addon übernimmt.' }));
  }

  const OLD_TABS = ['Hauptfenster', 'Dungeons', 'Quests', 'Hinweise & Warnungen', 'Zeit-Anzeigen', 'Battle Time', 'Shaman Time Forever', 'Cooldown Time', 'Komfort', 'Oberfläche', 'Stream & Speedrun', 'Allgemein'];

  function oldWindow(id) {
    const ms = menuState(id);
    const pages = pagesFor(id);
    const tabLabel = id === 'BattleTime' ? 'Battle Time' : id === 'StreamGoal' ? null : ms.oldTab || 'Hinweise & Warnungen';
    const tab = id === 'StreamGoal' ? pages[0] : window.OPTIONS_DATA.find((t) => t.label === tabLabel) || pages[0];
    const sub = tab.subs[ms.oldSub || 0] || tab.subs[0];
    const items = sub.items;
    const ctl = items.filter((i) => i[0] !== 'sec' && i[0] !== 'hint');
    const nCtl = ctl.length, nAdv = ctl.filter((i) => i[3]).length;
    const pins = [
      { tag: 'ÜBERLADEN', text: `${OLD_TABS.length} Reiter in einer Zeile; Klassen-Addon mit eigenem Reiter.`, file: 'UI/Options/Window.lua' },
      { tag: 'ÜBERLADEN', text: `„${sub.label || tab.label}“: ${nCtl} Controls, davon ${nAdv} advanced oder abhängig – alle auf einmal sichtbar, wenn „Alle Optionen“ an ist.`, file: 'LevelTimer_Core/Lib/OptionsBuilder.lua' },
      { tag: 'ALTBACKEN', text: 'Knöpfe „Vorschau: …“ zeigen die Wirkung nur kurz; Cooldown Time hat dafür eine feste Seitenvorschau.', file: 'UI/Options/Notifications.lua, UI/Options/Interface.lua, StreamGoal/Options.lua:113-117' },
      { tag: 'INKONSISTENT', text: 'Fuß mit Level-Time-Aktionen auf jeder Seite, auch bei anderen Addons.', file: 'UI/Options/Window.lua' },
    ];
    const tabsRow = id === 'StreamGoal'
      ? h('div', { class: 'old-tabs', role: 'tablist' }, pages.map((p, i) => h('button', { role: 'tab', 'aria-selected': String((ms.oldSub || 0) === i), onclick: () => { ms.oldSub = i; render(); } }, p.label)))
      : h('div', { class: 'old-tabs hot-host', role: 'tablist' }, OLD_TABS.map((t) => {
        const exists = window.OPTIONS_DATA.some((d) => d.label === t);
        return h('button', { role: 'tab', 'aria-selected': String(t === tabLabel), disabled: !exists || id === 'BattleTime', title: exists ? null : 'Nur Reiter mit Daten aus options-data.json sind anklickbar', onclick: () => { ms.oldTab = t; ms.oldSub = 0; render(); } }, t);
      }));
    const sgItems = id === 'StreamGoal' ? pages[ms.oldSub || 0].subs.flatMap((s) => [['sec', s.label], ...s.items]) : null;
    return h('div', {},
      h('div', { class: 'wow-window hot-host' },
        h('div', { class: 'old-head' }, h('h2', { text: id === 'StreamGoal' ? 'Stream Goal - Einstellungen' : 'Level Time - Einstellungen' }),
          h('span', { class: 'old-search', text: 'Suche …' }), h('span', { class: 'muted', text: '☑ Alle Optionen' })),
        tabsRow,
        h('div', { class: 'old-body' },
          h('div', { class: 'old-side' },
            id === 'StreamGoal' ? null : tab.subs.map((s, i) => h('button', { 'aria-current': String(s === sub), onclick: () => { ms.oldSub = i; render(); } }, s.label || tab.label)),
            h('button', { class: 'old-reset btn', type: 'button', onclick: () => notify('Nachbau: setzt im Spiel alle Werte dieser Seite zurück.') }, 'Seite zurücksetzen')),
          h('div', { class: 'old-content' }, oldItems(sgItems || items))),
        h('div', { class: 'old-foot' },
          ['Sitzungsrückblick', 'Neue Sitzung', 'Verlauf', 'Layout bearbeiten'].map((t, i) => h('button', { type: 'button', class: i === 3 ? 'primary' : '', onclick: () => notify(`Nachbau: „${t}“ ist eine Level-Time-Aktion und steht auf jeder Seite, auch bei Cooldown Time.`) }, t))),
        pin(1, 50, 9, pins[0]), pin(2, 60, 30, pins[1]), pin(4, 30, 96, pins[3])),
      h('p', { class: 'caption note', text: `Nachbau aus docs/clickdummy/project/options-data.json (echte Labels und Tooltips aus UI/Options/*.lua; Stream Goal aus StreamGoal/Options.lua). Zustand „Alle Optionen“ an. Reiter und Seiten sind klickbar.` }),
      pinList(pins));
  }

  function oldItems(items) {
    const out = [];
    let grid = h('div', { class: 'old-grid' });
    const flush = () => { if (grid.childNodes.length) out.push(grid); grid = h('div', { class: 'old-grid' }); };
    let previewPinned = false;
    for (const it of items) {
      const [type, label, tip] = it;
      if (type === 'sec') { flush(); out.push(h('div', { class: 'old-sec', text: label })); continue; }
      if (type === 'check') grid.append(h('div', { class: 'old-item', title: tip }, h('span', { class: 'box', text: it[4] ? '✓' : '' }), label));
      else if (type === 'slider') grid.append(h('div', { class: 'old-slider', title: tip }, h('span', { text: label }), h('span', { class: 'muted', text: '100 %' }), h('div', { class: 'track' })));
      else if (type === 'button') {
        const isPreview = /^Vorschau/.test(label);
        const el = h('span', { class: 'old-btn hot-host', title: tip, text: label });
        if (isPreview && !previewPinned) { el.append(pin(3, 100, 0, { tag: 'ALTBACKEN', text: 'Vorschau-Knopf statt dauerhafter Vorschau.', file: 'UI/Options/*.lua' })); previewPinned = true; }
        grid.append(el);
      } else if (type === 'hint') grid.append(h('div', { class: 'old-hint', text: label }));
      else grid.append(h('div', { class: 'old-item wide', title: tip }, h('span', { class: 'muted', text: `${label}` })));
    }
    flush();
    return out;
  }

  // Nachher: Suite-Shell
  function controlKey(page, sec, label) { return `${page}|${sec}|${label}`; }

  function afterMenu(id) {
    const pages = pagesFor(id);
    if (!pages) return h('div', { class: 'split' }, noUi(id), shellFrame(id, null));
    return shellFrame(id, pages);
  }

  const SHELL_ADDONS = [['LevelTimer', 'Level Time'], ['CooldownTime_Core', 'Cooldown Time'], ['BattleTime', 'Battle Time'], ['StreamGoal', 'Stream Goal']];
  const shellOwner = (id) => (id === 'ShamanTimeForever' || id === 'CooldownTime' ? 'CooldownTime_Core' : id === 'LevelTimer_Core' || id === 'LevelTimer_Archive' || id === 'LevelTimer_DataExtractor' ? 'LevelTimer' : id);

  function shellFrame(id, pages) {
    const owner = shellOwner(id);
    pages = pages || pagesFor(owner);
    const ms = menuState(id);
    if (ms.closed) return h('div', { class: 'card' }, h('p', { class: 'muted', text: 'Fenster geschlossen (wie Esc im Spiel).' }), h('button', { class: 'btn primary', type: 'button', onclick: () => { ms.closed = false; renderStage(); } }, 'Einstellungen öffnen (/lt)'));
    const page = pages.find((p) => p.label === ms.page) || pages[0];
    ms.page = page.label;
    const q = ms.query.trim().toLowerCase();
    const changedOn = (p) => p.subs.some((s) => s.items.some((it) => isChanged(ms, p.label, s.label, it)));
    const changedCount = page.subs.reduce((n, s) => n + s.items.filter((it) => isChanged(ms, page.label, s.label, it)).length, 0);
    const search = h('input', { class: 'text-input search', type: 'search', placeholder: 'Suchen …', 'aria-label': 'Einstellungen durchsuchen', value: ms.query });
    search.addEventListener('input', () => { ms.query = search.value; renderStage(); const s = $('.shell .search'); if (s) { s.focus(); s.setSelectionRange(s.value.length, s.value.length); } });
    const pick = h('select', { class: 'select addon-pick', 'aria-label': 'Addon wählen' }, SHELL_ADDONS.map(([v, t]) => h('option', { value: v, selected: v === owner, text: t })));
    pick.addEventListener('change', () => { state.addon = pick.value; $('#addon').value = pick.value; render(); });
    return h('div', { class: 'shell', role: 'dialog', 'aria-label': 'Einstellungen' },
      h('div', { class: 'shell-head' }, pick, h('h2', { text: 'Einstellungen' }), search,
        h('label', { class: 'toggle' }, h('input', { type: 'checkbox', checked: ms.all, onchange: (e) => { ms.all = e.target.checked; renderStage(); } }), 'Alle Optionen'),
        h('button', { class: 'close-btn', 'aria-label': 'Schließen', title: 'Schließen (Esc)', onclick: () => { ms.closed = true; renderStage(); } }, '✕')),
      h('div', { class: 'shell-body' },
        h('nav', { class: 'shell-nav', 'aria-label': 'Seiten' }, pages.map((p) => h('button', { 'aria-current': String(p === page), onclick: () => { ms.page = p.label; ms.query = ''; renderStage(); } },
          h('span', { text: p.label }), changedOn(p) ? h('span', { class: 'dot', title: 'Geändert gegenüber Standard' }) : null))),
        h('div', { class: 'shell-main' }, q ? searchResults(id, pages, q) : page.subs.map((s) => sectionView(id, page, s))),
        h('aside', { class: 'shell-preview', 'aria-label': 'Vorschau' }, previewFor(owner, ms))),
      h('div', { class: 'shell-foot' },
        h('button', { class: 'btn', disabled: changedCount === 0, onclick: () => { resetPage(ms, page); renderStage(); } }, changedCount ? `Seite zurücksetzen (${changedCount})` : 'Seite zurücksetzen'),
        h('span', { class: 'spacer' }),
        h('span', { class: 'note', text: 'Änderungen wirken sofort' })));
  }

  function itemDefault(it) { return it[0] === 'check' ? !!it[4] : it[0] === 'slider' ? 50 : ''; }
  function itemValue(ms, key, it) { return key in ms.values ? ms.values[key] : itemDefault(it); }
  function isChanged(ms, page, sec, it) { const k = controlKey(page, sec, it[1]); return k in ms.values && ms.values[k] !== itemDefault(it); }
  function resetPage(ms, page) { for (const k of Object.keys(ms.values)) if (k.startsWith(page.label + '|')) delete ms.values[k]; }

  const BASIC_LIMIT = 7;
  function sectionView(id, page, s, forceOpen = false) {
    const ms = menuState(id);
    const items = s.items.filter((it) => it[0] !== 'sec' && !/^Vorschau/.test(it[1]));  // Vorschau-Knöpfe: ersetzt durch Seitenvorschau
    const basic = items.filter((it) => !it[3]);
    const extra = basic.length > BASIC_LIMIT ? basic.slice(BASIC_LIMIT) : [];
    const adv = items.filter((it) => it[3]).concat(extra);
    const shown = basic.slice(0, BASIC_LIMIT);
    const key = page.label + '|' + s.label;
    const open = forceOpen || ms.all || !!ms.open[key];
    const advChanged = adv.filter((it) => isChanged(ms, page.label, s.label, it)).length;
    return h('section', { class: 'section' },
      h('div', { class: 'section-head' }, h('h3', { text: s.label || page.label })),
      h('div', { class: 'rows' }, shown.map((it) => control(id, page, s, it))),
      adv.length ? h('button', { class: 'disclosure', 'aria-expanded': String(open), onclick: () => { ms.open[key] = !open; renderStage(); } },
        h('span', { class: 'chev', 'aria-hidden': 'true', text: '›' }), `Erweitert (${adv.length})${advChanged ? ` · ${advChanged} geändert` : ''}`) : null,
      adv.length && open ? h('div', { class: 'rows' }, adv.map((it) => control(id, page, s, it))) : null);
  }

  function control(id, page, s, it) {
    const ms = menuState(id);
    const [type, label, tip] = it;
    const key = controlKey(page.label, s.label, label);
    const changed = isChanged(ms, page.label, s.label, it);
    const help = tip ? h('button', { class: 'help', type: 'button', title: tip, 'aria-label': `Hilfe: ${tip}` }, '?') : null;
    const set = (v) => { ms.values[key] = v; renderStage(); };
    const wrap = (cls, ...kids) => h('div', { class: `${cls}${changed ? ' is-changed' : ''}` }, ...kids);
    if (type === 'check') {
      return wrap('full check-row', h('label', { class: 'check' }, h('span', { class: 'changed', 'aria-hidden': 'true' }),
        h('input', { type: 'checkbox', checked: itemValue(ms, key, it), onchange: (e) => set(e.target.checked) }), h('span', { text: label }), help));
    }
    if (type === 'slider') {
      const v = itemValue(ms, key, it);
      const out = h('output', { text: `${v} %` });
      const input = h('input', { type: 'range', min: 0, max: 100, step: 5, value: v, 'aria-label': label });
      input.addEventListener('input', () => { out.textContent = `${input.value} %`; });
      input.addEventListener('change', () => set(Number(input.value)));
      return [h('div', { class: `ctl-label${changed ? ' is-changed' : ''}` }, h('span', { class: 'changed' }), label, help), h('div', { class: 'range' }, input, out)];
    }
    if (type === 'select') {
      const text = String(tip || '').replace(/[.]$/, '');
      const opts = text.includes(',') ? text.split(/,\s*/) : text.length <= 16 ? [text, 'Andere …'] : ['Standard', 'Andere …'];
      const sel = h('select', { class: 'select', 'aria-label': label, onchange: (e) => set(e.target.value) },
        opts.map((o) => h('option', { text: o, selected: itemValue(ms, key, it) === o })));
      return [h('div', { class: `ctl-label${changed ? ' is-changed' : ''}` }, h('span', { class: 'changed' }), label, it[5] ? h('span', { class: 'badge warn', text: 'neu' }) : null, help), sel];
    }
    if (type === 'button') return h('div', { class: 'full' }, h('button', { class: 'btn', type: 'button', title: tip, onclick: () => notify(`„${label}“: ${tip || 'öffnet im Spiel das zugehörige Fenster'}`) }, label));
    if (type === 'text') return [h('div', { class: 'ctl-label' }, label, help), h('input', { class: 'text-input', type: 'text', 'aria-label': label })];
    if (type === 'hint') return null;  // Erklärtexte nur als „?“-Tooltip (DESIGN.md)
    return h('div', { class: 'full ctl-label' }, h('span', { class: 'muted', text: label }), help);
  }

  function searchResults(id, pages, q) {
    const hits = [];
    for (const p of pages) for (const s of p.subs) {
      const items = s.items.filter((it) => it[0] !== 'sec' && (`${it[1]} ${it[2] || ''}`).toLowerCase().includes(q));
      if (items.length) hits.push(h('div', {}, h('div', { class: 'search-hit', text: `${p.label} › ${s.label || p.label}` }), sectionView(id, p, { ...s, items }, true)));
    }
    return hits.length ? hits : h('p', { class: 'empty', text: `Keine Einstellung zu „${q}“.` });
  }

  // Seitenvorschau je Addon: dauerhaft, mit Hintergrundwahl
  function previewFor(owner, ms) {
    const bg = ms.bg || 'dark';
    const bgPick = h('div', { class: 'segmented', role: 'group', 'aria-label': 'Hintergrund der Vorschau' },
      [['dark', 'Dunkel'], ['light', 'Hell'], ['chaos', 'Chaos']].map(([k, t]) => h('button', { 'aria-pressed': String(bg === k), onclick: () => { ms.bg = k; renderStage(); } }, t)));
    if (owner === 'CooldownTime_Core') {
      const c = h('canvas', { width: 176, height: 176, 'aria-label': 'Vorschau Stapel-Aura' });
      let n = 0, hold = 0, last = 0;
      animate(c, (t) => {
        if (t - last > 0.5) { last = t; if (n < MAX_STACKS) n++; else if (++hold > 4) { n = 0; hold = 0; } }
        const kind = ms.page === 'Schamane' ? 'lightning' : 'lunar';
        window.Art.compose(c, window.Art[kind](n, n >= MAX_STACKS, { t }), { bg, size: 176 });
      });
      return [h('h3', { text: 'Vorschau' }), c, bgPick, h('p', { class: 'note', text: 'Stapel 0 → Max, Max pulsiert dauerhaft.' })];
    }
    if (owner === 'StreamGoal') {
      return [h('h3', { text: 'Vorschau' }), h('div', { class: 'mini-window' }, h('b', { text: 'Bingo 3 × 3' }),
        h('div', { class: 'kv' }, h('span', { text: '✓ Chat-Witz erzählen' }), h('span', { text: 'erledigt' })),
        h('div', { class: 'kv' }, h('span', { text: '25 Kreaturen töten' }), h('span', { text: '0 / 25' })),
        h('div', { class: 'kv' }, h('span', { text: '3 Gebiete entdecken' }), h('span', { text: '0 / 3' }))),
        h('p', { class: 'note', text: 'Ersetzt die drei Vorschau-Knöpfe.' })];
    }
    if (owner === 'BattleTime') {
      return [h('h3', { text: 'Vorschau' }), h('div', { class: 'mini-window' }, h('b', { text: 'Übersicht · 3:07' }),
        h('div', { class: 'kv' }, h('span', { text: '4. Nerzal' }), h('span', { text: '989' })),
        h('div', { class: 'kv' }, h('span', { text: '1. Astrega' }), h('span', { text: '12K' })),
        h('div', { class: 'kv' }, h('span', { text: 'Türme' }), h('span', { text: '4/4 · 4/4' }))),
        h('p', { class: 'note', text: 'Beispieldaten, immer sichtbar.' })];
    }
    const xp = Object.entries(ms.values).find(([k]) => /XP-Balken\|?$/.test(k) || k.endsWith('|XP-Balken'));
    const showXp = xp ? xp[1] : true;
    return [h('h3', { text: 'Vorschau' }), h('div', { class: 'mini-window' }, h('b', { text: 'Level 42' }),
      h('div', { class: 'kv' }, h('span', { text: 'Spielzeit' }), h('span', { text: '1:23:45' })),
      h('div', { class: 'kv' }, h('span', { text: 'XP/h' }), h('span', { text: '48.210' })),
      h('div', { class: 'kv' }, h('span', { text: 'Level in' }), h('span', { text: '0:31:10' })),
      showXp ? h('div', { class: 'xpbar' }, h('i')) : null),
      h('p', { class: 'note', text: 'Reagiert sofort auf Schalter (z. B. XP-Balken).' })];
  }

  function renderMenus(stage) {
    const id = state.addon === 'suite' ? 'LevelTimer' : state.addon;
    const before = () => h('div', {}, h('div', { class: 'pane-label' }, 'Vorher · Ist-Zustand', h('span', { class: 'badge bad', text: scoreText(id, false) })), beforeMenu(id));
    const after = () => h('div', {}, h('div', { class: 'pane-label' }, 'Nachher · Suite-Shell', h('span', { class: 'badge ok', text: 'Ziel 40/40' })), afterMenu(id));
    if (state.addon === 'suite') stage.append(h('p', { class: 'note', style: 'margin-bottom:12px', text: 'Suite-Ansicht: Menüs am Beispiel Level Time. Einzelne Addons über die Addon-Wahl oben oder in der Shell.' }));
    if (state.mode === 'before') stage.append(before());
    else if (state.mode === 'after') stage.append(after());
    else stage.append(h('div', { class: 'split' }, before(), after()));
  }

  // ------------------------------------------------------------ Tab 2: Werkstatt
  function animate(canvasEl, draw) {
    animated.add({ el: canvasEl, draw });
  }
  function hudOpts(size = Math.round(192 * state.hud.scale)) {
    return { bg: state.hud.bg, layer: state.hud.layer, silhouette: state.hud.sil, size };
  }
  function seg(label, options, current, onPick) {
    return h('div', { class: 'field' }, h('span', { text: label }), h('div', { class: 'segmented', role: 'group', 'aria-label': label },
      options.map(([k, t]) => h('button', { 'aria-pressed': String(current === k), onclick: () => { onPick(k); renderStage(); } }, t))));
  }
  function check(label, value, onChange) {
    return h('label', { class: 'toggle' }, h('input', { type: 'checkbox', checked: value, onchange: (e) => { onChange(e.target.checked); renderStage(); } }), label);
  }

  function renderHud(stage) {
    const hud = state.hud;
    stage.append(h('div', { class: 'toolbar', role: 'toolbar', 'aria-label': 'Prüfstand' },
      seg('Hintergrund', [['dark', 'Dunkler Raid-Boden'], ['light', 'Heller Schnee/Heilig'], ['chaos', 'Chaotischer Boss-Spell']], hud.bg, (v) => (hud.bg = v)),
      seg('Größe', [[0.5, '50 %'], [1, '100 %'], [1.5, '150 %']], hud.scale, (v) => (hud.scale = v)),
      seg('Layer', [['combined', 'Kombiniert'], ['base', 'Nur Base (BLEND)'], ['glow', 'Nur Emissive (ADD)']], hud.layer, (v) => (hud.layer = v)),
      check('Silhouette (S/W)', hud.sil, (v) => (hud.sil = v)),
      check('FlipBook-Raster', hud.grid, (v) => (hud.grid = v))));
    const show = (m) => state.mode === 'split' || state.mode === m;
    // Während des Blitztests nur der Vergleich: andere Karten würden die Stufe verraten
    stage.append(h('div', { class: 'bench' }, state.flash.active ? stackCard(show) : [stackCard(show), moonCard(show), natureCard(show), otherSprites(show)]));
  }

  function beforeStack(theme, style, n, sil, layer) {
    const box = h('div', { class: `before-stack${sil ? ' sil' : ''}`, style: `transform:scale(${(192 * state.hud.scale) / 256})` });
    const pieces = (window.RING_PIECES[theme] || [])[style - 1];
    if (!pieces || layer === 'base') return { box, note: layer === 'base' ? 'Keine Basis-Schicht: alle 2.200 Aura-Bilder sind reine ADD-Texturen (AuraSprites.lua:55).' : null };
    const add = (step, idx, mirror, extra = '') => {
      const [x, y, w, hh] = pieces[idx];
      const left = mirror ? 256 - x - w : x;
      box.append(h('img', { src: `${AURA_BEFORE}${theme}/${style}_Ring_${step}.png`, alt: '', class: `${mirror ? 'mirror' : ''} ${extra}`, style: `left:${left}px;top:${y}px;width:${w}px;height:${hh}px` }));
    };
    for (let s = 1; s <= n; s++) { add(s, s - 1, false); add(s, s - 1, true); }
    if (n >= MAX_STACKS) { add('Max', 5, false, 'pulse'); add('Max', 5, true, 'pulse'); }
    return { box, note: null };
  }

  function stage256(content, note) {
    const size = Math.round(192 * state.hud.scale);
    const bg = window.Art.background(state.hud.sil ? 'light' : state.hud.bg, size, size).toDataURL();
    return h('div', { class: 'viewport', style: `width:${size}px;height:${size}px;background-image:url(${bg})` }, content, note ? h('div', { class: 'layer-note', text: note }) : null);
  }

  function stackCard(show) {
    const st = state.stack;
    const fl = state.flash;
    const col = (key, title, body, badge) => h('div', { class: 'col' }, h('div', { class: 'card-head' }, h('h3', { text: title }), badge), body);
    const bfr = beforeStack(st.theme, st.style, st.n, state.hud.sil, state.hud.layer);
    const blizz = h('canvas', { 'aria-label': 'Blizzard-Referenz' });
    const after = h('canvas', { 'aria-label': 'Nachher-Aura' });
    animate(blizz, (t) => window.Art.compose(blizz, window.Art.blizzardRef(st.n, st.n >= MAX_STACKS, { t }), hudOpts()));
    animate(after, (t) => window.Art.compose(after, afterSprite(st.theme, st.n, t), hudOpts()));
    const cover = (key) => (!fl.active ? null : fl.active === key ? h('div', { class: 'flash-cover', text: fl.hidden ? '?' : '' }) : h('div', { class: 'flash-cover', text: '—' }));
    const cols = [];
    if (show('before')) cols.push(col('before', 'Unser Vorher', h('div', { class: 'hot-host' }, stage256(bfr.box, bfr.note), cover('before'),
      pin(1, 50, 92, { tag: 'STACK-UX', text: 'Max legt nur ein Zusatzbild über Stufe 5: je nach Stil +4 % bis +103 % Licht (Mond-Stil 2: +4 %); der Puls endet nach 3 Durchgängen.', file: 'tools/artwork/aura_styles_*.go (…Max), UI/AlertEffects.lua:14-16' })),
    h('span', { class: 'badge bad', text: 'echte PNG' })));
    cols.push(col('blizz', 'Blizzard-Standard', h('div', { class: 'hot-host' }, blizz, cover('blizz')), h('span', { class: 'badge', text: 'Schema' })));
    if (show('after')) cols.push(col('after', 'Unser Nachher', h('div', { class: 'hot-host' }, after, cover('after')), h('span', { class: 'badge ok', text: 'Konzept' })));
    const nBtn = (t, f) => h('button', { class: 'btn', type: 'button', onclick: () => { st.n = Math.max(0, Math.min(MAX_STACKS, f(st.n))); renderStage(); } }, t);
    const themePick = h('select', { class: 'select', 'aria-label': 'Schadensart', onchange: (e) => { st.theme = e.target.value; renderStage(); } },
      THEMES.map((t) => h('option', { value: t, selected: t === st.theme, text: THEME_DE[t] })));
    const stylePick = h('select', { class: 'select', 'aria-label': 'Stil', onchange: (e) => { st.style = Number(e.target.value); renderStage(); } },
      [1, 2, 3, 4, 5].map((s) => h('option', { value: s, selected: s === st.style, text: `Stil ${s}` })));
    const variant = h('select', { class: 'select', 'aria-label': 'Variante für den Blitztest', onchange: (e) => { fl.variant = e.target.value; } },
      [['before', 'Vorher'], ['blizz', 'Blizzard'], ['after', 'Nachher']].map(([k, t]) => h('option', { value: k, selected: fl.variant === k, text: t })));
    const statText = Object.entries(fl.stats).map(([k, [ok, n]]) => `${{ before: 'Vorher', blizz: 'Blizzard', after: 'Nachher' }[k]} ${ok}/${n}`).join(' · ');
    return h('article', { class: 'card wide' },
      h('div', { class: 'card-head' }, h('h2', { text: 'Stapel-Auren: 3-Wege-Vergleich' }), h('span', { class: 'badge', text: fl.active ? 'Blitztest läuft' : `Stapel ${st.n} / ${MAX_STACKS}${st.n >= MAX_STACKS ? ' · Max' : ''}` })),
      h('div', { class: 'controls' }, nBtn('Stack −1', (n) => n - 1), nBtn('Stack +1', (n) => n + 1), nBtn('Max-Stack', () => MAX_STACKS), nBtn('Reset', () => 0), themePick, stylePick),
      h('div', { class: 'three' }, cols),
      h('div', { class: 'controls' }, h('span', { class: 'field' }, h('span', { text: '150-ms-Test' }), variant),
        h('button', { class: 'btn primary', type: 'button', onclick: () => flashTest() }, 'Blitz zeigen'),
        fl.hidden ? h('div', { class: 'answer', role: 'group', 'aria-label': 'Welche Stufe?' }, [0, 1, 2, 3, 4, 5].map((n) => h('button', { class: 'btn', type: 'button', onclick: () => flashAnswer(n) }, String(n)))) : null,
        h('span', { class: 'note', text: statText })),
      h('p', { class: 'note', text: 'Vorher: echte Bilder aus CooldownTime_Core/Media/Auras (Form Ring, Lagen aus AuraStyleData.lua, ADD über mix-blend-mode). Blizzard: schematisch (Buff-Symbol mit Zahl, Spell-Alert-Rand), keine Blizzard-Grafik.' }),
      pinList([{ tag: 'STACK-UX', text: 'Max legt nur ein Zusatzbild über Stufe 5: je nach Stil +4 % bis +103 % Licht (Mond-Stil 2: +4 %); der Puls endet nach 3 Durchgängen.', file: 'tools/artwork/aura_styles_lunar.go:49-54, UI/AlertEffects.lua:14-16' }]));
  }

  function flashTest() {
    const fl = state.flash;
    state.stack.n = Math.floor(Math.random() * (MAX_STACKS + 1));
    fl.active = fl.variant; fl.hidden = false; fl.truth = state.stack.n;
    // erst zeigen (Cover leer), nach 150 ms verdecken
    renderStage();
    const covers = document.querySelectorAll('.flash-cover');
    covers.forEach((c) => (c.style.background = 'transparent'));
    setTimeout(() => { fl.hidden = true; renderStage(); }, FLASH_MS);
  }
  function flashAnswer(n) {
    const fl = state.flash;
    const s = fl.stats[fl.active];
    s[1]++; if (n === fl.truth) s[0]++;
    fl.active = null; fl.hidden = false;
    renderStage();
  }

  function moonCard(show) {
    const m = state.moon;
    const c = h('canvas', { 'aria-label': 'Mondkin-Aura' });
    const stacks = Math.min(MAX_STACKS, Math.floor(m.astral / 20));
    animate(c, (t) => window.Art.compose(c, window.Art.lunar(stacks, m.astral >= 100, { t, eclipse: m.eclipse, astral: m.astral, centerPhase: m.phase }), hudOpts(Math.round(256 * state.hud.scale))));
    const slider = h('input', { type: 'range', min: 0, max: 100, value: m.astral, 'aria-label': 'Astral-Macht' });
    const out = h('output', { text: String(m.astral) });
    slider.addEventListener('input', () => { m.astral = Number(slider.value); out.textContent = slider.value; });
    slider.addEventListener('change', () => renderStage());
    const before = h('div', { class: 'col' }, h('h3', { text: 'Vorher: Mond-Stil 1 „Mondphasen“' }),
      h('img', { src: `${AURA_BEFORE}Lunar/1_Ring_5.png`, alt: 'Vorher: Mondphase Stufe 5, Linien-Schraffur', style: 'width:96px;image-rendering:auto;background:#101014' }),
      h('p', { class: 'note', text: 'Mond mit Linien-Schraffur, Radius 8–14 px (aura_styles_lunar.go:36-40).' }));
    return h('article', { class: 'card' },
      h('div', { class: 'card-head' }, h('h2', { text: 'Mondkin-Tester' }), h('span', { class: 'badge warn', text: 'Konzept' })),
      h('p', { class: 'note', text: 'Kein Mondkin-Addon im Repo (keine Eclipse/Astral-Power im Code); Konzept für die Lunar-Art von Cooldown Time.' }),
      h('div', { class: 'controls' }, h('span', { class: 'field' }, h('span', { text: 'Astral-Macht' }), slider, out)),
      h('div', { class: 'controls' },
        seg('Eclipse', [['lunar', 'Lunar'], ['solar', 'Solar']], m.eclipse, (v) => (m.eclipse = v)),
        seg('Mitte', [[0, 'Neumond'], [0.25, 'Sichel'], [0.5, 'Halbmond'], [1, 'Vollmond']], m.phase, (v) => (m.phase = v))),
      show('after') ? h('div', { class: 'viewport' }, c) : null,
      show('before') ? before : null);
  }

  function natureCard(show) {
    const c = h('canvas', { 'aria-label': 'Natur-Aura' });
    const st = state.stack;
    animate(c, (t) => window.Art.compose(c, window.Art.nature(st.n, st.n >= MAX_STACKS, { t }), hudOpts(Math.round(256 * state.hud.scale))));
    const fb = window.Art.flipbook((p) => window.Art.nature(MAX_STACKS, true, { t: p * (1 / 0.35) }));
    const sheet = h('canvas', { width: 256, height: 256, 'aria-label': 'FlipBook 4 × 4' });
    const g = sheet.getContext('2d');
    g.drawImage(window.Art.background('dark', 256, 256), 0, 0);
    g.globalCompositeOperation = 'lighter';
    g.drawImage(fb.sheet, 0, 0, 256, 256);
    g.globalCompositeOperation = 'source-over';
    if (state.hud.grid) window.Art.gridOverlay(g, fb, 0.5);
    const player = h('canvas', { width: 96, height: 96, 'aria-label': 'FlipBook-Wiedergabe 12 fps' });
    animate(player, (t) => {
      const i = Math.floor(t * 12) % fb.frames;
      const pg = player.getContext('2d');
      pg.drawImage(window.Art.background('dark', 96, 96), 0, 0);
      pg.globalCompositeOperation = 'lighter';
      pg.drawImage(fb.sheet, (i % fb.cols) * fb.cell, Math.floor(i / fb.cols) * fb.cell, fb.cell, fb.cell, 0, 0, 96, 96);
      pg.globalCompositeOperation = 'source-over';
    });
    const before = h('div', { class: 'col' }, h('h3', { text: 'Vorher: Natur-Stile 1–5 (Ring, Stufe 5)' }),
      h('div', { class: 'controls' }, [1, 2, 3, 4, 5].map((s) => h('img', { src: `${AURA_BEFORE}Nature/${s}_Ring_5.png`, alt: `Natur Stil ${s} Stufe 5`, style: 'width:56px;background:#101014' }))),
      h('p', { class: 'note', text: 'Leuchtgrüne Linien ohne Blatt-Silhouette; Max-Bild = Bogen mit Intensität 0,1 plus Knospen: Stil 1 und 5 gewinnen damit nur +10 % / +5 % Licht über Stufe 5 (aura_styles_nature.go:53-58).' }));
    return h('article', { class: 'card' },
      h('div', { class: 'card-head' }, h('h2', { text: 'Natur-Tester' }), h('span', { class: 'badge', text: `Stapel ${st.n}` })),
      show('after') ? h('div', { class: 'viewport' }, c) : null,
      show('after') ? h('div', { class: 'controls' }, h('div', { class: 'sheet-wrap' }, sheet), h('div', {}, player, h('p', { class: 'note', text: 'FlipBook 4 × 4, 128er Kacheln, 2 px Gutter, 12 fps, Schleife.' }))) : null,
      show('before') ? before : null);
  }

  function otherSprites(show) {
    const groups = [
      ['LevelTimer', 'Media/SparkleMapInk.tga', 'Media__SparkleMapInk.png', 'LevelTimer/Media/Sprites/SparkleMapInk.preview.png', 'NO_BLEED'],
      ['LevelTimer', 'Media/Icon.tga', 'Media__Icon.png', 'LevelTimer/Media/Sprites/Icon.preview.png', 'NO_BLEED'],
      ['BattleTime', 'BattleTime/Media/Icon.tga', 'BattleTime__Media__Icon.png', 'BattleTime/Media/Sprites/Icon.preview.png', 'NO_BLEED'],
      ['CooldownTime', 'CooldownTime/Media/Icon.tga', 'CooldownTime__Media__Icon.png', 'CooldownTime/Media/Sprites/Icon.preview.png', 'NO_BLEED'],
      ['StreamGoal', 'StreamGoal/Media/WheelRim.tga', 'StreamGoal__Media__WheelRim.png', 'StreamGoal/Media/Sprites/WheelRim.preview.png', 'ok'],
      ['CooldownTime_Core', 'CooldownTime_Core/Media/Auras/Holy/1_Ring_Max.tga', 'Auras/Holy/1_Ring_Max.png', null, 'EDGE_CLIPPED'],
      ['LevelTimer', 'Media/SparkleClockHands.tga', 'Media__SparkleClockHands.png', 'LevelTimer/Media/Sprites/SparkleClockHands.preview.png', 'DARK_FRINGE', 'DARK_FRINGE bleibt (Farbe im Master)'],
    ];
    const size = 96;
    const bg = window.Art.background(state.hud.bg, size, size).toDataURL();
    const cell = ([addon, src, png, after, code, afterCode], which) => {
      const path = which === 'before' ? `assets-before/${addon}/${png}` : after ? `pipeline/build/${after}` : null;
      return h('div', { class: 'sprite-cell' },
        h('div', { class: 'viewport', style: `background-image:url(${bg})` }, path ? h('img', { src: path, alt: src, style: state.hud.sil ? 'filter:brightness(0)' : '' }) : h('span', { class: 'note', text: 'neu zeichnen' })),
        h('code', { text: src }), which === 'before'
          ? h('span', { class: `badge ${code === 'ok' ? 'ok' : 'bad'}`, text: code })
          : h('span', { class: `badge ${afterCode || !after ? 'warn' : 'ok'}`, text: afterCode || (after ? 'ok nach build_sprites.py' : 'Generator anpassen') }));
    };
    return h('article', { class: 'card wide' },
      h('div', { class: 'card-head' }, h('h2', { text: 'Weitere Sprites der Suite (TGA-Inspektor)' }), h('span', { class: 'badge', text: '2.248 Texturen geprüft' })),
      show('before') ? h('div', {}, h('h3', { text: 'Vorher (echte Dateien)' }), h('div', { class: 'sprite-grid' }, groups.map((g) => cell(g, 'before')))) : null,
      show('after') ? h('div', {}, h('h3', { text: 'Nachher (durch die Pipeline gebaut: Dilation, 32-Bit-TGA)' }), h('div', { class: 'sprite-grid' }, groups.map((g) => cell(g, 'after')))) : null,
      h('p', { class: 'note', text: 'Befunde aus pipeline/reports/validation.json. Nachher-Bilder sind echte Ausgaben von build_sprites.py build (pipeline/build/).' }));
  }

  // ------------------------------------------------------------ Tab 3: Board
  function crop(src, imgW, x, y, w, hh, dispW) {
    const s = dispW / w;
    return h('div', { class: 'crop', role: 'img', 'aria-label': `Ausschnitt aus ${src}`, style: `width:${dispW}px;height:${Math.round(hh * s)}px;background-image:url(${SHOT + src});background-size:${Math.round(imgW * s)}px auto;background-position:-${Math.round(x * s)}px -${Math.round(y * s)}px` });
  }

  function specHead(name) {
    return h('div', { class: 'spec-head' }, h('b', { text: name }), h('span', { class: 'help', title: 'Hilfe' }, '?'), h('span', { class: 'close-btn', 'aria-hidden': 'true' }, '✕'));
  }
  function specNav(items) { return h('div', { class: 'spec-nav' }, items.map((t, i) => h('span', { class: i === 0 ? 'on' : '', text: t }))); }
  function specControls() {
    return h('div', { class: 'rows' }, h('div', { class: 'ctl-label' }, 'Größe'), h('div', { class: 'range' }, h('input', { type: 'range', value: 60, 'aria-label': 'Größe', tabindex: -1 }), h('output', { text: '60 %' })),
      h('label', { class: 'check full' }, h('input', { type: 'checkbox', checked: true, tabindex: -1 }), 'Anzeigen'));
  }
  function spriteThumb(kind, n) {
    const c = h('canvas', { 'aria-label': `Sprite ${kind}` });
    animate(c, (t) => window.Art.compose(c, window.Art[kind](n, n >= MAX_STACKS, { t }), { bg: state.hud.bg, size: 96 }));
    return c;
  }

  function renderBoard(stage) {
    const rows = [
      { id: 'LevelTimer', name: 'Level Time', before: [crop('UIandUXOverhaul.png', 1186, 10, 0, 330, 80, 180), crop('UIandUXOverhaul.png', 1186, 20, 145, 245, 110, 140), crop('UIandUXOverhaul.png', 1186, 21, 110, 460, 32, 180), crop('UIandUXOverhaul.png', 1186, 282, 145, 450, 92, 180), h('img', { src: 'assets-before/LevelTimer/Media__SparkleStar.png', alt: 'SparkleStar', style: 'width:48px' })], nav: ['Hauptfenster', 'Dungeons', 'Quests'], art: 'lunar' },
      { id: 'BattleTime', name: 'Battle Time', before: [crop('score.png', 1502, 60, 125, 420, 40, 180), h('span', { class: 'note', text: 'eine Seite, kein Seitenmenü' }), h('span', { class: 'note', text: 'kein eigener Knopf; Klick auf Balken/Kopf' }), h('span', { class: 'note', text: 'Knopf „Vorschau mit Beispieldaten“' }), h('img', { src: 'assets-before/BattleTime/BattleTime__Media__Icon.png', alt: 'Battle-Time-Icon', style: 'width:48px' })], nav: ['Übersicht', 'Karte', 'Ansagen'], art: 'lightning' },
      { id: 'CooldownTime_Core', name: 'Cooldown Time', before: [crop('settings-auras.png', 1722, 700, 0, 330, 36, 180), crop('settings-auras.png', 1722, 20, 40, 245, 190, 140), crop('settings-auras.png', 1722, 20, 252, 110, 40, 90), crop('settings-auras.png', 1722, 1440, 25, 270, 310, 120), h('img', { src: `${AURA_BEFORE}Lunar/1_Ring_Max.png`, alt: 'Lunar Max', style: 'width:48px;background:#101014' })], nav: ['Alarme', 'Abklingzeiten', 'Auren'], art: 'lunar' },
      { id: 'ShamanTimeForever', name: 'Shaman Time Forever', before: [crop('settings-auras.png', 1722, 836, 0, 180, 36, 140), h('span', { class: 'note', text: 'eigener Top-Reiter' }), h('span', { class: 'note', text: 'Fuß mit Level-Time-Aktionen' }), crop('settings-auras.png', 1722, 282, 495, 240, 115, 150), crop('maelstrom-5-stacks.jpg', 1060, 370, 280, 270, 280, 96)], nav: ['Auren', 'Schamane', 'Töne'], art: 'lightning' },
      { id: 'StreamGoal', name: 'Stream Goal', before: [crop('goal-bingo.png', 300, 0, 0, 140, 28, 140), h('span', { class: 'note', text: '5 Seiten im eigenen Fenster + 3 Unterseiten in Level Time' }), h('span', { class: 'note', text: '3 Vorschau-Knöpfe' }), crop('goal-bingo.png', 300, 100, 25, 105, 95, 96), h('img', { src: 'assets-before/StreamGoal/StreamGoal__Media__WheelRim.png', alt: 'Glücksrad-Rand', style: 'width:48px' })], nav: ['Ziel-Karten', 'Bingo', 'Glücksrad'], art: 'nature' },
    ];
    const note = (t) => h('span', { class: 'note', text: t });
    rows.push(
      { id: 'LevelTimer_Core', name: 'Level Time Core', before: [note('liefert Kopf (CreateWindowHeader)'), note('liefert Seitenleiste (OptionsBuilder)'), note('liefert Knöpfe (CreateButton)'), note('liefert Controls + SetSidePanel'), note('keine Sprites')], nav: ['(Shell aller Addons)'], art: null },
      { id: 'CooldownTime', name: 'Cooldown Time', before: [note('keine eigene Oberfläche'), note('Seiten aus Cooldown Time Core'), note('—'), note('—'), h('img', { src: 'assets-before/CooldownTime/CooldownTime__Media__Icon.png', alt: 'Cooldown-Time-Icon', style: 'width:48px' })], nav: ['(Seiten aus dem Core)'], art: null },
      { id: 'LevelTimer_Archive', name: 'Level Time Archive', before: [note('keine Oberfläche (Daten, Load-on-Demand)'), note('—'), note('—'), note('—'), note('—')], nav: ['—'], art: null },
      { id: 'LevelTimer_DataExtractor', name: 'Data Extractor', before: [note('Kopf 44 (CheckList.lua:31) statt 40'), note('eine Liste, kein Seitenmenü'), note('Widgets.CreateButton'), note('Blizzard-InputBoxTemplate (CheckList.lua:137)'), note('keine Sprites')], nav: ['Prüf-Liste'], art: null },
    );
    const heads = ['Addon', 'Kopf / Titel', 'Navigation', 'Knopf / Aktion', 'Control & Vorschau', 'Sprite'];
    const showBefore = state.mode !== 'after', showAfter = state.mode !== 'before';
    const grid = (which) => h('div', { class: 'board', role: 'table', 'aria-label': `Konsistenz-Board ${which}` },
      heads.map((t) => h('div', { class: 'bh', role: 'columnheader', text: t })),
      rows.flatMap((r) => [
        h('div', { class: 'rowname', role: 'rowheader', text: r.name }),
        ...(which === 'Vorher' ? r.before.map((el) => h('div', { role: 'cell' }, el))
          : [h('div', { role: 'cell' }, specHead(r.name)), h('div', { role: 'cell' }, specNav(r.nav)),
            h('div', { role: 'cell' }, h('div', { class: 'controls' }, h('button', { class: 'btn', type: 'button', onclick: () => notify(`${r.name}: gleicher Knopf, gleiche Stelle (Fuß links).`) }, 'Seite zurücksetzen'))),
            h('div', { role: 'cell' }, specControls()), h('div', { role: 'cell' }, r.art ? spriteThumb(r.art, 4) : h('span', { class: 'note', text: 'keine Sprites' }))]),
      ]));
    if (showBefore) stage.append(h('div', { class: 'pane-label' }, 'Vorher · echte Ausschnitte (Screenshots, Media-Dateien)', h('span', { class: 'badge bad', text: '4 Kopf-Stile · 3 Knopf-Stile · 2 Vorschau-Muster' })), grid('Vorher'));
    if (showBefore && showAfter) stage.append(h('div', { style: 'height:24px' }));
    if (showAfter) stage.append(h('div', { class: 'pane-label' }, 'Nachher · eine Designsprache', h('span', { class: 'badge ok', text: '1 Kopf · 1 Knopf · 1 Vorschau · 1 Sprite-Grammatik' })), grid('Nachher'));
    stage.append(h('p', { class: 'note', style: 'margin-top:12px', text: 'Level-Time-Ausschnitte stammen aus dem v3.0-Screenshot (vor dem Wechsel auf Theme.NEUTRAL); die Struktur (Reiter, Vorschau-Knopf, Fuß) gilt bis heute.' }));
  }

  // ------------------------------------------------------------ Inspektor
  function scoreText(id, after) {
    if (after) return '40/40 (Ziel)';
    const a = addonById(id);
    if (!a || !a.scores) return 'n/a';
    const s = a.scores;
    return applicable(s) === 8 ? `${sum(s)}/40` : `${sum(s)}/${applicable(s) * 5} ≈ ${norm40(s)}/40`;
  }
  function bar(v) { return h('span', { class: 'bar5', 'aria-label': v == null ? 'n/a' : `${v} von 5` }, [1, 2, 3, 4, 5].map((i) => h('i', { class: v != null && i <= v ? 'on' : '' }))); }

  function renderInspector() {
    const ins = $('#inspector');
    ins.replaceChildren();
    const a = state.addon === 'suite' ? null : addonById(state.addon);
    const rows = window.CATEGORIES.map((c, i) => h('tr', {}, h('td', { text: c }), h('td', {}, bar(window.SUITE_SCORE[i])),
      h('td', { text: a ? (a.scores && a.scores[i] != null ? String(a.scores[i]) : 'n/a') : String(window.SUITE_SCORE[i]) }), h('td', { text: '5' })));
    ins.append(h('section', {}, h('h2', { text: 'Score Vorher → Nachher' }),
      h('table', { class: 'score-table' }, h('thead', {}, h('tr', {}, h('th', { text: 'Kategorie' }), h('th', { text: 'Suite' }), h('th', { text: a ? a.name : 'Suite' }), h('th', { text: 'Ziel' }))),
        h('tbody', {}, rows),
        h('tfoot', {}, h('tr', {}, h('td', { text: 'Summe' }), h('td', { text: `${sum(window.SUITE_SCORE)}/40` }), h('td', { text: a ? scoreText(a.id, false) : `${sum(window.SUITE_SCORE)}/40` }), h('td', { text: '40' })))),
      h('p', { class: 'note', text: 'Ziel = Zielbild des Clickdummys; belegt erst nach Umsetzung und Ingame-Test (Quality Gate).' })));
    const list = a ? a.swaps : window.ADDONS.flatMap((x) => x.swaps.slice(0, 1).map((s) => [`${x.name}: ${s[0]}`, s[1]]));
    if (list.length) ins.append(h('section', {}, h('h2', { text: 'Slop & Stilbruch → Handwerk' }),
      h('ul', { class: 'swap-list' }, list.map(([from, to]) => h('li', {}, h('span', { class: 'from', text: from }), h('span', { class: 'to', text: `→ ${to}` }))))));
    if (a) {
      ins.append(h('section', {}, h('h2', { text: 'Inventar' }), h('dl', { class: 'kv-list' },
        h('dt', { text: '.toc' }), h('dd', { text: a.toc }), h('dt', { text: 'Ordner' }), h('dd', { text: a.folder }),
        h('dt', { text: 'UI-Ansatz' }), h('dd', { text: a.framework }), h('dt', { text: 'Lua-Dateien' }), h('dd', { text: String(a.lua) }),
        h('dt', { text: 'Menüs' }), h('dd', { text: a.menus }), h('dt', { text: 'Sprites' }), h('dd', { text: a.sprites || 'keine' }))));
      ins.append(h('section', {}, h('h2', { text: 'Dateien' }), h('ul', { class: 'swap-list' }, a.files.map((f) => h('li', {}, h('code', { text: f }))))));
      const v = window.VALIDATION[a.id];
      if (v) ins.append(h('section', {}, h('h2', { text: 'Sprite-Validator' }), h('p', { class: 'muted', text: `${v.textures} Texturen, ${v.with_issues} mit Befund` }),
        h('dl', { class: 'kv-list' }, Object.entries(v.codes).flatMap(([k, n]) => [h('dt', { text: k }), h('dd', { text: String(n) })]))));
    }
    ins.append(h('section', {}, h('h2', { text: 'Gemeinsame Tokens & Pipeline' }), h('dl', { class: 'kv-list' }, window.TOKENS.flatMap(([k, v]) => [h('dt', { text: k }), h('dd', { text: v })]))));
  }

  // ------------------------------------------------------------ Rendern
  function renderStage() {
    animated.clear();
    const stage = $('#stage');
    stage.replaceChildren();
    if (state.tab === 'menus') renderMenus(stage);
    else if (state.tab === 'hud') renderHud(stage);
    else renderBoard(stage);
  }
  function render() { syncChrome(); renderStage(); renderInspector(); }

  const t0 = performance.now();
  const reduce = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  function frame(now) {
    const t = reduce ? 1.2 : (now - t0) / 1000;
    for (const a of animated) if (a.el.isConnected) a.draw(t);
    requestAnimationFrame(frame);
  }

  // Startzustand aus dem Hash, z. B. #tab=hud&mode=after&addon=StreamGoal (für Links und Detektor-Läufe)
  const params = new URLSearchParams(location.hash.slice(1));
  if (['menus', 'hud', 'board'].includes(params.get('tab'))) state.tab = params.get('tab');
  if (['before', 'after', 'split'].includes(params.get('mode'))) state.mode = params.get('mode');
  if (params.get('addon') && addonById(params.get('addon'))) state.addon = params.get('addon');

  buildChrome();
  render();
  requestAnimationFrame(frame);
})();
