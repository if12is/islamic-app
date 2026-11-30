// Drives the Flutter web build in headless Chromium and takes screenshots.
//
//   NODE_PATH=$(npm root -g) node tool/web_check/shot.cjs <url> <outDir> '<steps json>' [light|dark] [ar|en]
//
// Steps (run in order), e.g.
//   [{"wait":3000},{"shot":"home"},{"click":[195,800]},{"wait":1500},{"shot":"tab2"},
//    {"drag":[[195,600],[195,200]]},{"key":"Escape"},{"shot":"scrolled"}]
// Coordinates are CSS pixels of a 390x844 phone viewport. Screenshots are 2x.
// Onboarding is skipped by seeding the preference the app reads on web.
// Build the app first:  flutter build web --release --no-tree-shake-icons --no-web-resources-cdn
// and serve build/web, e.g.  (cd build/web && python3 -m http.server 8801 &)
const { chromium } = require('playwright');
const fs = require('fs');
(async () => {
  const [url = 'http://127.0.0.1:8801/', out = '/tmp/web_check', stepsJson = '[{"wait":4000},{"shot":"home"}]', scheme = 'light', lang = 'ar'] = process.argv.slice(2);
  fs.mkdirSync(out, { recursive: true });
  const b = await chromium.launch({ args: ['--no-sandbox', '--use-gl=swiftshader', '--enable-unsafe-swiftshader'] });
  const ctx = await b.newContext({ viewport: { width: 390, height: 844 }, deviceScaleFactor: 2, locale: lang, colorScheme: scheme });
  await ctx.addInitScript(() => {
    try {
      localStorage.setItem('flutter.is_first_launch', 'false');
    } catch (_) {}
  });
  const p = await ctx.newPage();
  const errors = [];
  p.on('pageerror', (e) => errors.push(String(e).slice(0, 300)));
  p.on('console', (m) => { if (m.type() === 'error') errors.push('console: ' + m.text().slice(0, 300)); });
  await p.goto(url);
  for (const s of JSON.parse(stepsJson)) {
    if (s.wait) await p.waitForTimeout(s.wait);
    if (s.click) await p.mouse.click(s.click[0], s.click[1]);
    if (s.drag) {
      const [[x1, y1], [x2, y2]] = s.drag;
      await p.mouse.move(x1, y1); await p.mouse.down(); await p.mouse.move(x2, y2, { steps: 12 }); await p.mouse.up();
    }
    if (s.key) await p.keyboard.press(s.key);
    if (s.shot) { await p.screenshot({ path: `${out}/${s.shot}.png` }); console.log('shot', `${out}/${s.shot}.png`); }
  }
  if (errors.length) console.log('ERRORS:\n' + [...new Set(errors)].join('\n'));
  await b.close();
})();
