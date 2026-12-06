# Design compare

The Kalighat opening and Welcome these scripts compared frame by frame were replaced by Porcelain's Welcome
(2026-12-06), and the comparison tools went with them. What stays:

- `splash_png.js` renders the native-splash "a" (scale 1 in dp, bounds centred) as transparent PNGs into
  `assets/brand/`: `node tool/design_compare/splash_png.js assets/brand` (Node with Playwright).
