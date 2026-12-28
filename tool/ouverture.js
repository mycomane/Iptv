// Dessine le logo de l'écran d'ouverture (tool/ouverture.svg, 160 points) dans
// toutes les tailles d'Android et de l'iPhone. Il faut Playwright.
//   node tool/ouverture.js
const fs = require('fs');
const path = require('path');
const { chromium } = require('playwright');

const root = path.join(__dirname, '..');
const svg = fs.readFileSync(path.join(__dirname, 'ouverture.svg'), 'utf8');
const ios = 'ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImage';
const res = 'android/app/src/main/res/drawable-';
const files = {
  [`${ios}.png`]: 1, [`${ios}@2x.png`]: 2, [`${ios}@3x.png`]: 3,
  [`${res}mdpi/ouverture.png`]: 1, [`${res}hdpi/ouverture.png`]: 1.5,
  [`${res}xhdpi/ouverture.png`]: 2, [`${res}xxhdpi/ouverture.png`]: 3,
  [`${res}xxxhdpi/ouverture.png`]: 4,
};

(async () => {
  const browser = await chromium.launch();
  for (const [file, scale] of Object.entries(files)) {
    const size = 160 * scale;
    const page = await browser.newPage({ viewport: { width: size, height: size } });
    await page.setContent(
      `<style>body{margin:0}svg{display:block;width:${size}px;height:${size}px}</style>${svg}`);
    fs.mkdirSync(path.dirname(path.join(root, file)), { recursive: true });
    await page.screenshot({ path: path.join(root, file), omitBackground: true });
    await page.close();
  }
  await browser.close();
})();
