// Draws every cover, manga page and video scene layer for the practice site.
// Usage: node render.js <output dir>   (needs Playwright)
const fs = require('fs');
const path = require('path');
const { chromium } = require('playwright');

const out = path.resolve(process.argv[2]);
const titles = JSON.parse(fs.readFileSync(path.join(__dirname, '../content/titles.json')));

const palettes = [
  ['#14233f', '#e8573f', '#f3d9b1', '#2f4d73'], ['#f2c14e', '#23395b', '#fbf3df', '#d9643a'],
  ['#1f4d46', '#f0ebd8', '#e9a23b', '#2f7568'], ['#d9482b', '#fdf0dc', '#2a1f2d', '#b0331b'],
  ['#2b1f47', '#f28f79', '#f7e3c8', '#553a7a'], ['#a9d0cf', '#17344a', '#f5f1e6', '#5d9aa0'],
  ['#efe6d5', '#b7372b', '#28292e', '#cdbd9f'], ['#0f2f4f', '#7fc6c1', '#f4ecd6', '#1c517c'],
];

const rng = (seed) => () => ((seed = (seed * 16807) % 2147483647) / 2147483647);

function ridge(rand, w, h, base, amp, steps) {
  let d = `M0 ${h} L0 ${base}`;
  for (let i = 1; i <= steps; i++) {
    const x = (w * i) / steps, y = i === steps ? base : base - amp * rand();
    d += ` Q${x - w / steps / 2} ${y - amp * 0.5} ${x} ${y}`;
  }
  return `${d} L${w} ${h} Z`;
}

const motifs = [
  (c, r) => `<circle cx="${220 + r() * 220}" cy="330" r="150" fill="${c[1]}"/>` +
    [520, 610, 700].map((y, i) => `<path d="${ridge(r, 640, 960, y, 90, 5)}" fill="${i % 2 ? c[0] : c[3]}" stroke="${c[2]}" stroke-width="3"/>`).join(''),
  (c, r) => { let s = `<circle cx="450" cy="230" r="90" fill="${c[2]}"/>`;
    for (let y = 440; y < 980; y += 52) for (let x = (y / 52 % 2 | 0) * 52 - 52; x < 720; x += 104)
      s += [52, 38, 24, 10].map((q, i) => `<circle cx="${x}" cy="${y}" r="${q}" fill="${i % 2 ? c[2] : c[3]}"/>`).join('');
    return s; },
  (c, r) => { let s = ''; for (let i = 0; i < 9; i++) { const x = 40 + i * 70, h = 260 + r() * 460;
    s += `<rect x="${x}" y="${960 - h}" width="56" height="${h}" fill="${i % 3 ? c[3] : c[1]}"/>`;
    for (let k = 0; k < 5; k++) if (r() > .35) s += `<rect x="${x + 14}" y="${990 - h + k * 56}" width="26" height="30" fill="${c[2]}"/>`; }
    return `<circle cx="150" cy="190" r="70" fill="${c[2]}"/>` + s; },
  (c, r) => Array.from({ length: 12 }, (_, i) => `<path d="M320 520 L${320 + 900 * Math.cos(i * Math.PI / 6)} ${520 + 900 * Math.sin(i * Math.PI / 6)} L${320 + 900 * Math.cos((i + .5) * Math.PI / 6)} ${520 + 900 * Math.sin((i + .5) * Math.PI / 6)} Z" fill="${c[3]}"/>`).join('') +
    `<circle cx="320" cy="520" r="170" fill="${c[1]}"/><circle cx="320" cy="520" r="120" fill="${c[2]}"/>`,
  (c, r) => Array.from({ length: 26 }, () => { const x = r() * 640, y = 160 + r() * 700, s = 24 + r() * 60;
    return `<path d="M${x} ${y} q${s} ${-s} ${s * 2} 0 q${-s} ${s} ${-s * 2} 0" fill="${[c[1], c[2], c[3]][r() * 3 | 0]}" transform="rotate(${r() * 360} ${x} ${y})"/>`; }).join(''),
  (c, r) => `<circle cx="320" cy="360" r="210" fill="${c[2]}"/><path d="M130 640 h380 l-60 110 h-260 z" fill="${c[1]}"/><path d="M320 200 v430 l190 -40 z" fill="${c[3]}"/><path d="M308 260 v370 l-140 -30 z" fill="${c[1]}"/>` +
    [760, 820, 880].map((y) => `<path d="M0 ${y} ${Array.from({ length: 8 }, (_, i) => `q40 ${i % 2 ? 26 : -26} 80 0`).join(' ')} V960 H0Z" fill="${y == 820 ? c[0] : c[3]}"/>`).join(''),
];

const cover = (title, i) => {
  const c = palettes[i % palettes.length], r = rng(i * 7919 + 17);
  return `<body style="margin:0;background:${c[0]}"><svg width="640" height="960" style="position:absolute">${motifs[i % motifs.length](c, r)}</svg>
  <div style="position:absolute;left:36px;right:36px;top:34px;font:800 58px/1.02 'DejaVu Sans Condensed',sans-serif;letter-spacing:-1.5px;color:${c[2]};background:${c[0]};padding:14px 18px 18px;width:fit-content;max-width:532px;box-sizing:border-box">${title}</div></body>`;
};

const lines = [
  ['The lamp was lit again.', 'Nobody has climbed up there in years.', 'Then who is it waving to?', 'Look. Out past the breakwater.', 'Something is waving back.'],
  ['You came by boat?', 'By tide. The boat was only company.', 'We kept your place at the table.', 'It has been a long time.', 'The soup is still warm.'],
  ['Leave the light on tonight.', 'And if nothing comes?', 'Then it will know the way tomorrow.', 'The sea went quiet.', 'And the lamp burned on.'],
];

function mangaPage(ch, p) {
  const r = rng(ch * 1000 + p * 37 + 5), ink = '#16171a';
  const rows = [[1, 1.3, .9], [1.4, .8, 1], [.8, 1, 1.4], [1, 1, 1], [1.9, 1.1]][p - 1];
  const total = rows.reduce((a, b) => a + b), W = 900, H = 1300, m = 36, g = 16;
  let y = m, s = '', said = false;
  rows.forEach((row, ri) => {
    const h = (H - 2 * m - g * (rows.length - 1)) * row / total, split = r() > .45 ? .35 + r() * .3 : 1;
    let x = m;
    (split === 1 ? [1] : [split, 1 - split]).forEach((f, ci) => {
      const w = (W - 2 * m - (split === 1 ? 0 : g)) * f, id = `c${ri}${ci}`, k = (p + ri * 2 + ci + ch) % 4, night = k === 1;
      let art = `<rect width="${w}" height="${h}" fill="${night ? ink : '#fff'}"/>`;
      if (k === 0) art += `<rect width="${w}" height="${h}" fill="url(#dots)"/><circle cx="${w * .7}" cy="${h * .4}" r="${h * .24}" fill="#fff" stroke="${ink}" stroke-width="3"/><path d="${ridge(r, w, h, h * .8, h * .22, 4)}" fill="${ink}"/>`;
      if (k === 1) art += Array.from({ length: 40 }, () => `<circle cx="${r() * w}" cy="${r() * h * .7}" r="${1 + r() * 2.4}" fill="#fff"/>`).join('') +
        `<path d="M${w * .3} ${h} l12 ${-h * .55} h36 l12 ${h * .55}z" fill="#fff"/><rect x="${w * .3 + 8}" y="${h * .36}" width="44" height="${h * .1}" fill="#fff"/><path d="M${w * .3 + 30} ${h * .41} L${w} ${h * .16} V${h * .62}Z" fill="#fff" opacity=".5"/>`;
      if (k === 2) art += Array.from({ length: 9 }, (_, i) => `<path d="M0 ${h * .45 + i * h * .07} ${Array.from({ length: 12 }, (_, j) => `q${w / 24} ${j % 2 ? 12 : -12} ${w / 12} 0`).join(' ')}" fill="none" stroke="${ink}" stroke-width="${1 + i * .8}"/>`).join('') +
        `<path d="M${w * .35} ${h * .5} h${w * .3} l${-w * .06} ${h * .12} h${-w * .18}z" fill="${ink}"/><path d="M${w * .5} ${h * .15} v${h * .34} l${w * .13} ${-h * .04}z" fill="#fff" stroke="${ink}" stroke-width="4"/>`;
      if (k === 3) { const cx = w * .5, cy = h * .56, q = Math.min(w, h) * .3;
        art += Array.from({ length: 48 }, (_, i) => { const a = i * Math.PI / 24; return `<path d="M${cx + q * 1.5 * Math.cos(a)} ${cy + q * 1.5 * Math.sin(a)} L${cx + 1200 * Math.cos(a)} ${cy + 1200 * Math.sin(a)}" stroke="${ink}" stroke-width="${1 + r() * 4}"/>`; }).join('') +
          `<path d="M${cx - q * 1.4} ${h} Q${cx - q} ${cy + q * .8} ${cx} ${cy + q * .8} T${cx + q * 1.4} ${h}Z" fill="${ink}"/><circle cx="${cx}" cy="${cy}" r="${q}" fill="#fff" stroke="${ink}" stroke-width="5"/><path d="M${cx - q} ${cy} A${q} ${q} 0 0 1 ${cx + q} ${cy} Q${cx + q * .4} ${cy - q * .5} ${cx} ${cy - q * .1} T${cx - q} ${cy}Z" fill="${ink}"/><ellipse cx="${cx - q * .36}" cy="${cy + q * .25}" rx="${q * .09}" ry="${q * .17}" fill="${ink}"/><ellipse cx="${cx + q * .36}" cy="${cy + q * .25}" rx="${q * .09}" ry="${q * .17}" fill="${ink}"/><path d="M${cx - q * .14} ${cy + q * .62} q${q * .14} ${q * .1} ${q * .28} 0" fill="none" stroke="${ink}" stroke-width="4"/>`; }
      s += `<g transform="translate(${x} ${y})"><clipPath id="${id}"><rect width="${w}" height="${h}"/></clipPath><g clip-path="url(#${id})">${art}</g><rect width="${w}" height="${h}" fill="none" stroke="${ink}" stroke-width="6"/></g>`;
      if (!said && (w > 480 || ri === rows.length - 1)) { said = true; const t = lines[ch - 1][p - 1], tw = Math.min(w - 40, t.length * 13 + 70);
        s += `<g transform="translate(${x + 20} ${y + 20})"><rect width="${tw}" height="66" rx="33" fill="#fff" stroke="${ink}" stroke-width="4"/><text x="${tw / 2}" y="42" text-anchor="middle" textLength="${tw - 56}" lengthAdjust="spacingAndGlyphs" font-family="DejaVu Sans" font-weight="700" font-size="22" fill="${ink}">${t}</text></g>`; }
      x += w + g;
    });
    y += h + g;
  });
  return `<body style="margin:0;background:#fff"><svg width="${W}" height="${H}"><defs><pattern id="dots" width="9" height="9" patternUnits="userSpaceOnUse" patternTransform="rotate(45)"><circle cx="4" cy="4" r="1.9" fill="${ink}"/></pattern></defs>${s}</svg></body>`;
}

const scenes = [['#0f1f3d', '#e8573f', '#23406b', '#0a1428'], ['#f2a65a', '#fdf0dc', '#a8492f', '#3b1f2b'], ['#123c3a', '#f0ebd8', '#1f5f58', '#08201f']];
const layer = (body) => `<body style="margin:0;background:transparent"><svg width="2560" height="720">${body}</svg></body>`;
const wave = (y) => `M0 ${y} ` + Array.from({ length: 32 }, (_, i) => `q40 ${i % 2 ? 22 : -22} 80 0`).join(' ') + ' V720 H0Z';

(async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage();
  const shoot = async (html, w, h, file, type = 'jpeg') => {
    fs.mkdirSync(path.dirname(path.join(out, file)), { recursive: true });
    await page.setViewportSize({ width: w, height: h });
    await page.setContent(html);
    await page.screenshot({ path: path.join(out, file), type, ...(type === 'png' ? { omitBackground: true } : { quality: 82 }) });
  };
  let i = 0;
  for (const type of ['manga', 'anime'])
    for (const t of titles[type]) await shoot(cover(t.title, i++), 640, 960, `covers/${t.slug}.jpg`);
  for (let ch = 1; ch <= 3; ch++) for (let p = 1; p <= 5; p++) await shoot(mangaPage(ch, p), 900, 1300, `pages/${ch}/${p}.jpg`);
  for (const [n, c] of scenes.entries()) {
    const r = rng(n * 97 + 11), half = ridge(r, 1280, 720, 470, 130, 7);
    await shoot(layer(`<rect width="2560" height="720" fill="${c[0]}"/><circle cx="880" cy="260" r="120" fill="${c[1]}"/>`), 1280, 720, `layers/${n + 1}/sky.png`, 'png');
    await shoot(layer(`<path d="${half}" fill="${c[2]}"/><path d="${half}" fill="${c[2]}" transform="translate(1280)"/>`), 2560, 720, `layers/${n + 1}/hills.png`, 'png');
    await shoot(layer(`<path d="${wave(560)}" fill="${c[3]}"/>`), 2560, 720, `layers/${n + 1}/sea.png`, 'png');
    await shoot(layer(`<path d="M20 170 h200 l-34 56 h-132z" fill="${c[1]}"/><path d="M120 10 v150 l80 -16z" fill="${c[1]}"/><path d="M112 40 v120 l-62 -12z" fill="${c[2]}"/>`), 240, 230, `layers/${n + 1}/boat.png`, 'png');
  }
  await browser.close();
})();
