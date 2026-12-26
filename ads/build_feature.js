// The Google Play feature graphic: feature.html -> store/play/feature-graphic.png
//
//   node ads/build_feature.js
//
// Needs puppeteer-core and Google Chrome (CHROME_PATH overrides the lookup).

const puppeteer = require('puppeteer-core');
const path = require('path');
const { pathToFileURL } = require('url');
const chromePath = require('./chrome');

const OUT = path.join(__dirname, '..', 'store', 'play', 'feature-graphic.png');

async function main() {
  const browser = await puppeteer.launch({
    executablePath: chromePath(),
    headless: 'new',
    args: ['--no-sandbox', '--allow-file-access-from-files'],
    defaultViewport: { width: 1024, height: 500, deviceScaleFactor: 1 },
  });
  const page = await browser.newPage();
  await page.goto(pathToFileURL(path.join(__dirname, 'feature.html')).href, {
    waitUntil: 'networkidle0',
  });
  await page.evaluate(() => document.fonts.ready);
  // Play rejects a feature graphic with an alpha channel.
  await page.screenshot({ path: OUT, omitBackground: false });
  await browser.close();
  console.log(OUT);
}

main().catch((e) => {
  console.error(e);
  process.exit(1);
});
