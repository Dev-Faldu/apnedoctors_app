// Draws the two Google Play graphics in Porcelain, from the same a as the app icon (tool/brand/brand_png.js):
//   node tool/store/store_art.js ../../docs/store          (Node with Playwright)
// icon-512.png: the app icon at 512 × 512 (Play: 32-bit PNG). feature-graphic.png: 1024 × 500 (Play: PNG, no alpha).
// Colours are Porcelain's day tokens (porcelain_tokens.g.dart); the words are the app's own (Welcome's headline and the
// store's short description in docs/product/play-console.md).
const fs = require('fs');
const path = require('path');
const { chromium } = require('playwright');
const [outDir] = process.argv.slice(2);

// Inlined: a page set from a string can't load a file:// font.
const font = 'data:font/ttf;base64,' +
  fs.readFileSync(path.resolve(__dirname, '../../assets/fonts/PlusJakartaSans-VF.ttf')).toString('base64');
const ink = '#1C1C1E', muted = '#6E6E73', brand = '#C8302B', eyes = '#1A1410';
const lilac = '#EEEAFD', sky = '#E3EDFF', blush = '#FDE4EC', peach = '#FFE9E1', mint = '#DDF4E7';

// The a in its own units (core/brand/living_a.dart): bowl centre at the origin, bounds -53..72 × -52..54.
const a = (width) => {
  const s = width / 125;
  return `<g transform="scale(${s}) translate(-9.5 -1)">` +
    `<g fill="none" stroke="${brand}" stroke-width="16" stroke-linecap="round">` +
    `<circle r="45"/><path d="M45 -44 V26 Q45 46 64 46"/></g>` +
    `<g fill="${eyes}"><circle cx="-16" cy="-6" r="8"/><circle cx="16" cy="-6" r="8"/></g></g>`;
};

const icon = `<svg width="512" height="512" viewBox="-256 -256 512 512" xmlns="http://www.w3.org/2000/svg">
  <defs><linearGradient id="g" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0" stop-color="#FFFFFF"/><stop offset="1" stop-color="#F7F6F3"/></linearGradient></defs>
  <rect x="-256" y="-256" width="512" height="512" fill="url(#g)"/>${a(512 * 75 / 132)}</svg>`;

// The feature graphic: the words on the left, the a in its white disc on soft pastel rings on the right (Welcome's
// first open), three pastel touches at most.
const feature = `<!DOCTYPE html><html><head><style>
  @font-face { font-family: PJS; src: url('${font}'); font-weight: 200 800; }
  body { margin: 0; width: 1024px; height: 500px; background: #FFFFFF; font-family: PJS; overflow: hidden; }
  .words { position: absolute; left: 72px; top: 118px; width: 520px; }
  .lockup { display: flex; align-items: center; gap: 2px; font-weight: 700; font-size: 30px; color: ${ink};
    letter-spacing: -0.5px; margin-bottom: 30px; }
  h1 { margin: 0; font-weight: 800; font-size: 62px; line-height: 1.04; letter-spacing: -2px; color: ${ink}; }
  p { margin: 22px 0 0; font-weight: 500; font-size: 23px; line-height: 1.4; color: ${muted}; }
  .art { position: absolute; right: 70px; top: 50px; width: 400px; height: 400px; }
</style></head><body>
  <div class="words">
    <div class="lockup"><svg width="34" height="30" viewBox="-53 -52 125 106">${a(125)}</svg>pneDoctors</div>
    <h1>Health that feels<br>like home.</h1>
    <p>Book verified doctors. Your medicines,<br>records and fam in one place.</p>
  </div>
  <svg class="art" viewBox="-200 -200 400 400" xmlns="http://www.w3.org/2000/svg">
    <defs><filter id="s" x="-50%" y="-50%" width="200%" height="200%">
      <feDropShadow dx="0" dy="10" stdDeviation="16" flood-color="#1C1C1E" flood-opacity="0.10"/>
      <feDropShadow dx="0" dy="1" stdDeviation="1.5" flood-color="#1C1C1E" flood-opacity="0.06"/></filter></defs>
    <circle r="196" fill="${lilac}" opacity="0.55"/>
    <circle r="150" fill="${sky}" opacity="0.8"/>
    <circle r="108" fill="${blush}"/>
    <circle cx="150" cy="-128" r="14" fill="${peach}"/>
    <circle cx="-158" cy="118" r="10" fill="${mint}"/>
    <circle r="76" fill="#FFFFFF" filter="url(#s)"/>
    ${a(84)}
  </svg>
</body></html>`;

(async () => {
  const browser = await chromium.launch();
  const shot = async (name, w, h, html) => {
    const page = await browser.newPage({ viewport: { width: w, height: h }, deviceScaleFactor: 1 });
    await page.setContent(html, { waitUntil: 'load' });
    await page.evaluate(() => document.fonts.ready);
    await page.screenshot({ path: `${outDir}/${name}` });
    await page.close();
  };
  await shot('icon-512.png', 512, 512, `<html><body style="margin:0">${icon}</body></html>`);
  await shot('feature-graphic.png', 1024, 500, feature);
  await browser.close();
})();
