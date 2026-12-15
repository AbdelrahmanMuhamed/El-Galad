// بيحوّل ملفات SVG اللي في نفس الفولدر لـPNG في assets/icon.
// شغّله كده:  node tool/icon/render.js
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');

const here = __dirname;
const out = path.resolve(here, '..', '..', 'assets', 'icon');

const jobs = [
  ['icon.svg', 'icon.png', false],
  ['icon_foreground.svg', 'icon_foreground.png', true],
  ['icon_monochrome.svg', 'icon_monochrome.png', true],
];

(async () => {
  fs.mkdirSync(out, { recursive: true });
  const browser = await chromium.launch();
  for (const [svg, png, transparent] of jobs) {
    const page = await browser.newPage({
      viewport: { width: 1024, height: 1024 },
      deviceScaleFactor: 1,
    });
    const body = fs.readFileSync(path.join(here, svg), 'utf8');
    await page.setContent(
      '<!DOCTYPE html><html><head><style>html,body{margin:0;padding:0;' +
      'background:transparent;}svg{display:block;}</style></head><body>' +
      body + '</body></html>',
      { waitUntil: 'load' }
    );
    await page.screenshot({
      path: path.join(out, png),
      omitBackground: transparent,
      clip: { x: 0, y: 0, width: 1024, height: 1024 },
    });
    await page.close();
    console.log('wrote', png);
  }
  await browser.close();
})();
