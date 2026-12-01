// Drives the Flutter web build in headless Chromium and takes screenshots —
// the extended sibling of shot.cjs, used for the Liquid Glass work.
//
//   NODE_PATH=$(npm root -g) node tool/web_check/glass_shot.cjs <url> <outDir> '<steps json>' [light|dark] [ar|en]
//
// Steps run in order:
//   {"wait":ms}  {"click":[x,y]}  {"drag":[[x1,y1],[x2,y2]]}  {"scroll":[x,y,dy]}
//   {"type":"text"}  {"key":"Escape"}  {"shot":"name"}  {"burst":[count,gapMs,"prefix"]}
// Coordinates are CSS pixels of a 390x844 phone (VW / VH env override it).
// Screenshots are 2x (DSF env). REDUCE=1 emulates prefers-reduced-motion.
// The theme and language are seeded through localStorage the way
// shared_preferences stores them on the web (`flutter.<key>`, JSON-encoded);
// SEED='{"flutter.glass_quality":"\"solid\""}' seeds anything else, e.g. the
// glass settings. Onboarding is skipped automatically.
//
// Build first:  flutter build web --release --no-tree-shake-icons --no-web-resources-cdn
// then serve:   (cd build/web && python3 -m http.server 8811 &)
// Software rendering is slow (~300 ms per screenshot), so a burst cannot
// capture a 1.6 s animation frame by frame; for that, render the widget at a
// fixed progress in a widget test (see test/splash_reveal_test.dart).
const { chromium } = require('playwright');
const fs = require('fs');
(async () => {
  const [url = 'http://127.0.0.1:8811/', out = '/tmp/web_check', stepsJson = '[{"wait":4000},{"shot":"home"}]', scheme = 'light', lang = 'ar'] = process.argv.slice(2);
  fs.mkdirSync(out, { recursive: true });
  const seed = Object.assign(
    { 'flutter.is_first_launch': 'false', 'flutter.theme_mode': JSON.stringify(scheme === 'dark' ? 'ThemeMode.dark' : 'ThemeMode.light'), 'flutter.app_locale': JSON.stringify(lang) },
    JSON.parse(process.env.SEED || '{}'),
  );
  const b = await chromium.launch({ args: ['--no-sandbox', '--use-gl=swiftshader', '--enable-unsafe-swiftshader'] });
  const ctx = await b.newContext({ viewport: { width: +(process.env.VW || 390), height: +(process.env.VH || 844) }, deviceScaleFactor: +(process.env.DSF || 2), locale: lang, colorScheme: scheme, reducedMotion: process.env.REDUCE ? 'reduce' : 'no-preference' });
  await ctx.addInitScript((seedJson) => {
    try {
      const s = JSON.parse(seedJson);
      if (!sessionStorage.getItem('seeded')) {
        for (const k of Object.keys(s)) localStorage.setItem(k, s[k]);
        sessionStorage.setItem('seeded', '1');
      }
    } catch (_) {}
  }, JSON.stringify(seed));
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
    if (s.scroll) { await p.mouse.move(s.scroll[0], s.scroll[1]); await p.mouse.wheel(0, s.scroll[2]); }
    if (s.type) await p.keyboard.type(s.type);
    if (s.key) await p.keyboard.press(s.key);
    if (s.burst) {
      const [n, gap, prefix] = s.burst;
      const t0 = Date.now();
      const times = [];
      for (let i = 0; i < n; i++) {
        await p.screenshot({ path: `${out}/${prefix}${String(i).padStart(2, '0')}.png` });
        times.push(Date.now() - t0);
        if (gap) await p.waitForTimeout(gap);
      }
      console.log('burst', prefix, n, 'at ms:', times.join(','));
    }
    if (s.shot) { await p.screenshot({ path: `${out}/${s.shot}.png` }); console.log('shot', `${out}/${s.shot}.png`); }
  }
  if (errors.length) console.log('ERRORS:\n' + [...new Set(errors)].join('\n'));
  await b.close();
})();
