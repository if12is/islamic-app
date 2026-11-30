// Looks at docs/index.html the way a visitor would, on a phone and on a desktop:
// scrolls the whole page, hovers the tour phones, flips the gallery tabs, opens a
// feature sheet and the image viewer, and reports console errors, failed requests,
// images without alt text or dimensions, images stretched or blurry for their box,
// and horizontal overflow. Screenshots land in $OUT for a human to look at.
//
//   NODE_PATH=$(npm root -g) node tool/web_check/site_check.cjs
//
// Env: OUT (default /tmp/claude-0/shots/site/check), PORT (8841).
const { chromium } = require('playwright');
const http = require('http');
const fs = require('fs');
const path = require('path');

const DOCS = path.resolve(__dirname, '..', '..', 'docs');
const OUT = process.env.OUT || '/tmp/claude-0/shots/site/check';
const PORT = +(process.env.PORT || 8841);
fs.mkdirSync(OUT, { recursive: true });

const types = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.png': 'image/png', '.webp': 'image/webp', '.jpg': 'image/jpeg', '.mp4': 'video/mp4', '.json': 'application/json' };
const server = http.createServer((req, res) => {
  let p = decodeURIComponent(req.url.split('?')[0]);
  if (p.endsWith('/')) p += 'index.html';
  const f = path.join(DOCS, p);
  if (!f.startsWith(DOCS) || !fs.existsSync(f) || fs.statSync(f).isDirectory()) { res.writeHead(404); res.end(); return; }
  const stat = fs.statSync(f);
  const range = req.headers.range;
  if (range) { // video
    const [a, b] = range.replace('bytes=', '').split('-');
    const start = +a, end = b ? +b : stat.size - 1;
    res.writeHead(206, { 'content-type': types[path.extname(f)] || 'application/octet-stream', 'content-range': `bytes ${start}-${end}/${stat.size}`, 'accept-ranges': 'bytes', 'content-length': end - start + 1 });
    fs.createReadStream(f, { start, end }).pipe(res);
    return;
  }
  res.writeHead(200, { 'content-type': types[path.extname(f)] || 'application/octet-stream', 'content-length': stat.size });
  fs.createReadStream(f).pipe(res);
});

async function run(browser, name, viewport, hover) {
  const ctx = await browser.newContext({ viewport, deviceScaleFactor: 1, locale: 'ar', isMobile: !hover, hasTouch: !hover });
  const page = await ctx.newPage();
  const problems = [];
  page.on('console', (m) => { if (m.type() === 'error' && !/fonts\.g|api\.github|ERR_(TUNNEL|NAME|INTERNET|CONNECTION)/.test(m.text())) problems.push('console: ' + m.text().slice(0, 160)); });
  page.on('pageerror', (e) => problems.push('pageerror: ' + String(e).slice(0, 160)));
  page.on('response', (r) => { if (r.status() >= 400 && r.url().includes(`:${PORT}`)) problems.push(`HTTP ${r.status()} ${r.url()}`); });
  await page.route(/fonts\.(googleapis|gstatic)\.com|api\.github\.com/, (r) => r.abort());
  await page.goto(`http://127.0.0.1:${PORT}/`, { waitUntil: 'load' });
  await page.waitForTimeout(800);

  // scroll the whole page in screen-sized steps, so lazy images load
  const total = await page.evaluate(() => document.documentElement.scrollHeight);
  let shot = 0;
  for (let y = 0; y < total; y += viewport.height - 80) {
    await page.evaluate((v) => window.scrollTo(0, v), y);
    await page.waitForTimeout(450);
    await page.screenshot({ path: `${OUT}/${name}_${String(shot++).padStart(2, '0')}.png` });
  }

  // overflow and image audit
  const audit = await page.evaluate(() => {
    const out = { overflowX: document.documentElement.scrollWidth > document.documentElement.clientWidth + 1, imgs: [] };
    document.querySelectorAll('img').forEach((img) => {
      if (!img.complete) return;
      const r = img.getBoundingClientRect();
      const issues = [];
      if (img.getAttribute('alt') === null) issues.push('no alt attribute');
      if (!img.hasAttribute('width') || !img.hasAttribute('height')) issues.push('no width/height');
      if (img.naturalWidth === 0 && r.width > 0) issues.push('failed to load');
      if (img.naturalWidth && r.width && img.naturalWidth < r.width * 0.9 && !img.closest('.fcard')) issues.push(`upscaled ${img.naturalWidth}px into ${Math.round(r.width)}px`);
      const dw = img.getAttribute('width'), dh = img.getAttribute('height');
      if (dw && dh && img.naturalWidth && Math.abs(img.naturalWidth / img.naturalHeight - dw / dh) > 0.01) issues.push(`attribute ratio ${dw}x${dh} != natural ${img.naturalWidth}x${img.naturalHeight}`);
      if (issues.length) out.imgs.push(`${img.getAttribute('src')}: ${issues.join('; ')}`);
    });
    return out;
  });
  if (audit.overflowX) problems.push('horizontal overflow');
  problems.push(...audit.imgs);

  // feature sheet
  await page.evaluate(() => document.getElementById('features').scrollIntoView());
  await page.waitForTimeout(500);
  await page.locator('.fcard').first().click();
  await page.waitForTimeout(600);
  await page.screenshot({ path: `${OUT}/${name}_sheet.png` });
  await page.keyboard.press('Escape');

  // tour: hover (desktop) or tap (touch) the long phones
  const devices = page.locator('.device.long');
  const n = await devices.count();
  for (let i = 0; i < Math.min(n, 4); i++) {
    const d = devices.nth(i);
    await d.scrollIntoViewIfNeeded();
    if (hover) await d.hover(); else await d.tap();
    await page.waitForTimeout(2600);
    await d.screenshot({ path: `${OUT}/${name}_tour_long_${i}.png` });
    if (!hover) await d.tap();
  }
  await page.evaluate(() => document.getElementById('tour').scrollIntoView());

  // gallery: both tabs, then the viewer
  await page.evaluate(() => document.getElementById('gallery').scrollIntoView());
  await page.waitForTimeout(600);
  await page.screenshot({ path: `${OUT}/${name}_gallery_cards.png` });
  await page.click('#tab-screens');
  await page.waitForTimeout(700);
  await page.screenshot({ path: `${OUT}/${name}_gallery_screens.png` });
  await page.locator('#strip-screens .shot button').first().click();
  await page.waitForTimeout(500);
  await page.screenshot({ path: `${OUT}/${name}_viewer.png` });
  await page.keyboard.press('Escape');

  // dark theme, top of the page
  await page.evaluate(() => { document.documentElement.dataset.theme = 'dark'; window.scrollTo(0, 0); });
  await page.waitForTimeout(500);
  await page.screenshot({ path: `${OUT}/${name}_dark_top.png` });

  console.log(`\n== ${name} (${viewport.width}x${viewport.height}): ${total}px tall, ${shot} screens`);
  if (problems.length) [...new Set(problems)].forEach((p) => console.log('  ! ' + p)); else console.log('  no problems found');
  await ctx.close();
}

server.listen(PORT, '127.0.0.1', async () => {
  const browser = await chromium.launch({ args: ['--no-sandbox'] });
  try {
    await run(browser, 'mobile', { width: 390, height: 844 }, false);
    await run(browser, 'desktop', { width: 1280, height: 800 }, true);
  } finally {
    await browser.close();
    server.close();
  }
});
