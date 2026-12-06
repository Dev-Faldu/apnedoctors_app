// Renders the native splash and the app icon in Porcelain (docs/design/porcelain/canvas/AppIcon.dc.html):
// a porcelain tile (white to #F7F6F3), the "a" alone.
//   node tool/brand/brand_png.js assets/brand        (Node with Playwright)
// then: dart run flutter_native_splash:create && dart run flutter_launcher_icons
//
// The splash a is 76.8 dp wide (the board's 86 px svg box, the a 125/140 of it), its bounds centred: exactly where
// and how big Welcome's first frame draws it (features/welcome/pz_welcome.dart, `PzWelcome.splashA`), so the
// hand-over has no blink. Files are at 4 px per dp.
const { chromium } = require('playwright');
const [outDir] = process.argv.slice(2);

// The a in its own units: bowl centre at the origin; bounds -53..72 × -52..54 (core/brand/living_a.dart).
const BOUNDS = { l: -53, t: -52, w: 125, h: 106 };
const a = ({ width, eyes = true, ink = '#1A1410', stroke = '#C8302B' }) => {
  const s = width / BOUNDS.w;
  const cx = BOUNDS.l + BOUNDS.w / 2, cy = BOUNDS.t + BOUNDS.h / 2;
  return `<g transform="scale(${s}) translate(${-cx} ${-cy})">` +
    `<g fill="none" stroke="${stroke}" stroke-width="16" stroke-linecap="round">` +
    `<circle r="45"/><path d="M45 -44 V26 Q45 46 64 46"/></g>` +
    (eyes ? `<g fill="${ink}"><circle cx="-16" cy="-6" r="8"/><circle cx="16" cy="-6" r="8"/></g>` : '') +
    `</g>`;
};
const tile = (px) => `<defs><linearGradient id="g" x1="0" y1="0" x2="0" y2="1">` +
  `<stop offset="0" stop-color="#FFFFFF"/><stop offset="1" stop-color="#F7F6F3"/></linearGradient></defs>` +
  `<rect x="${-px / 2}" y="${-px / 2}" width="${px}" height="${px}" fill="url(#g)"/>`;

// The board's tile is 132 with the a 75 wide (84 × 125/140): the a is 0.568 of the tile.
const A_OF_TILE = 75 / 132;
const SPLASH_A = 86 * 125 / 140 * 4;
const files = [
  // native splash: transparent, the a 76.8 dp wide; Android 12 keeps it inside its 192 dp circle
  ['splash_a.png', 640, a({ width: SPLASH_A })],
  ['splash_a_android12.png', 1152, a({ width: SPLASH_A })],
  // iOS and the stores: the whole tile, opaque
  ['icon.png', 1024, tile(1024) + a({ width: 1024 * A_OF_TILE })],
  // Android adaptive: 108 dp layers, about 72 dp of it seen; the a is 0.568 of what is seen
  ['android-icon-background.png', 1024, tile(1024)],
  ['android-icon-foreground.png', 1024, a({ width: 1024 * 72 / 108 * A_OF_TILE })],
  ['android-icon-monochrome.png', 1024, a({ width: 1024 * 72 / 108 * A_OF_TILE, eyes: false, stroke: '#FFFFFF' })],
];

(async () => {
  const browser = await chromium.launch();
  for (const [name, px, art] of files) {
    const page = await browser.newPage({ viewport: { width: px, height: px }, deviceScaleFactor: 1 });
    await page.setContent(`<html><body style="margin:0;background:transparent"><svg width="${px}" height="${px}" ` +
      `viewBox="${-px / 2} ${-px / 2} ${px} ${px}" xmlns="http://www.w3.org/2000/svg">${art}</svg></body></html>`);
    await page.screenshot({ path: `${outDir}/${name}`, omitBackground: !name.startsWith('icon') && !name.includes('background') });
    await page.close();
  }
  await browser.close();
})();
