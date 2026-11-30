// Regenerates every screenshot the website (docs/index.html) uses, from a fresh
// web build of the app, with one command:
//
//   NODE_PATH=$(npm root -g) node tool/web_check/site_shots.cjs --build
//
// Needs: Flutter on PATH (or FLUTTER=/path/to/flutter), Playwright with Chromium,
// Python 3 with Pillow (WebP) - see tool/web_check/site_img.py. Takes about
// 12-15 minutes on a 4-core box: ~1 min build, ~45 phone shots, ~40 poster cards.
//
// Flags
//   --build          build tool/web_check/site_preview.dart into build/web_site first
//                    (skipped when build/web_site exists and --build is absent)
//   --only=a,b       only these shot or card names (see SHOTS / CARDS below)
//   --skip-cards     phone shots only      --cards-only   re-compose the cards only
//   --jobs=N         parallel browsers (default 3)
//   --dry            do not write into docs/ (raw PNGs still land in $RAW)
// Env: RAW (scratch PNGs, default /tmp/claude-0/shots/site/raw), PORT (8843).
//
// What it does
//   1. serves build/web_site (the real app + tool/web_check/site_preview.dart:
//      fake data, a fake "playing" surah, a scripted recitation engine, and
//      ?p=<page> routes - see that file's header);
//   2. for each entry of SHOTS opens a fresh browser context (390x844 CSS px,
//      2x, Arabic, Cairo, the clock frozen at an early afternoon), runs the
//      steps, screenshots the app only (the site's CSS draws the phone frame
//      and status bar) and writes docs/assets/{screens,long}/<name>.webp;
//   3. tall "long" shots are rendered in a tall viewport and trimmed to where
//      the content ends (the width/height attributes in docs/index.html are
//      patched to match);
//   4. composes the poster cards (docs/assets/cards/*.webp, 720x1280, and the
//      1080x1920 home.jpg used as the social preview) from those same shots with
//      tool/web_check/site_card.html.
//
// Idempotent: the same build gives the same files. Every shot is retried when
// the page errored or came out blank.
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');
const http = require('http');
const { execFileSync, spawnSync } = require('child_process');

const ROOT = path.resolve(__dirname, '..', '..');
const DOCS = path.join(ROOT, 'docs');
const ASSETS = path.join(DOCS, 'assets');
const BUILD = path.join(ROOT, 'build', 'web_site');
const RAW = process.env.RAW || '/tmp/claude-0/shots/site/raw';
const PORT = +(process.env.PORT || 8843);
const IMG = path.join(__dirname, 'site_img.py');

const argv = process.argv.slice(2);
const flag = (n) => argv.includes('--' + n);
const opt = (n, d) => { const a = argv.find((x) => x.startsWith('--' + n + '=')); return a ? a.split('=')[1] : d; };
const ONLY = opt('only') ? opt('only').split(',') : null;
const JOBS = +opt('jobs', 3);
const DRY = flag('dry');

// ------------------------------------------------------------------ world
const VW = 390, VH = 844, DSF = 2;
// 2026-11-30, 15:10 in Cairo: after Asr, an hour before Maghrib (evening adhkar are due).
const NOW = new Date('2026-11-30T13:10:00Z');
const TZ = 'Africa/Cairo';
// Cairo, pinned by hand so the header never shows a "guessed location" note.
const PREFS = {
  'flutter.is_first_launch': 'false',
  'flutter.user_latitude': '30.0444',
  'flutter.user_longitude': '31.2357',
  'flutter.location_is_manual': 'true',
  'flutter.user_city': JSON.stringify('القاهرة، مصر'),
  'flutter.seasonal_intro_enabled': 'false',
  'flutter.user_display_name': JSON.stringify('محمد'),
};
// Bottom-bar tab centres in Arabic (the bar is mirrored), y = VH - 51.
const TAB_X = { home: 343, quran: 285, azkar: 230, wird: 173, prayer: 118 };

// ------------------------------------------------------------------ shots
// kind: 'screen' (390x844) | 'long' (tall, trimmed). steps run after boot.
//   {wait}, {tab}, {click:[x,y]}, {swipe:[x,y,dy]} (drag, scrolls the list by -dy),
//   {type:'text'}, {key}. q is the harness query string (see site_preview.dart).
const up = (dy, x = 195, y = 640) => ({ swipe: [x, y, dy] });
// A short nudge back down, which brings the condensed tab bar back.
const back = { swipe: [195, 300, -70] };
const SHOTS = [
  // ---- the five tabs
  { name: 'home', q: 'p=home&audio=1', steps: [] },
  { name: 'home_dark', q: 'p=home&audio=1', dark: true, steps: [] },
  { name: 'glass_condensed', q: 'p=home&audio=1', steps: [up(380), { wait: 1800 }] },
  { name: 'prayer_times', q: 'p=home', steps: [{ tab: 'prayer' }] },
  { name: 'prayer_log', q: 'p=home', steps: [{ tab: 'prayer' }, up(560), back, { wait: 600 }] },
  { name: 'prayer_tools', q: 'p=home', steps: [{ tab: 'prayer' }, up(900), back, { wait: 600 }] },
  { name: 'quran', q: 'p=home&audio=1', steps: [{ tab: 'quran' }] },
  { name: 'quran_index', q: 'p=home', steps: [{ tab: 'quran' }, up(420), back, { wait: 600 }] },
  { name: 'quran_dark', q: 'p=home', dark: true, steps: [{ tab: 'quran' }, up(420), back, { wait: 600 }] },
  { name: 'azkar', q: 'p=home', steps: [{ tab: 'azkar' }] },
  { name: 'azkar_cards', q: 'p=home', steps: [{ tab: 'azkar' }, up(560), back, { wait: 600 }] },
  { name: 'tasbih', q: 'p=home', steps: [{ tab: 'azkar' }, up(200), back, { wait: 600 }] },
  { name: 'wird', q: 'p=home', steps: [{ tab: 'wird' }] },
  // ---- pushed pages
  { name: 'reader', q: 'p=reader&s=18', steps: [] },
  { name: 'reader_green', q: 'p=reader&s=18&rt=mushafGreen', steps: [] },
  { name: 'reader_blue', q: 'p=reader&s=36&rt=mushafBlue', steps: [] },
  { name: 'reader_dark', q: 'p=reader&s=18&rt=dark', dark: true, steps: [] },
  { name: 'recitation', q: 'p=recitation&stop=16', noSettle: true, steps: [{ click: [195, 733] }, { wait: 5200 }] },
  // Taller than a phone: the summary sits below the fold of a real one, so this
  // one is only a source for the zoomed poster (raw: not published as a screen).
  { name: 'recitation_summary', q: 'p=recitation_done', raw: true, vh: 1300, noSettle: true, steps: [{ click: [195, 1189] }, { wait: 12000 }] },
  { name: 'which_ayah', q: 'p=identify&stop=2', noSettle: true, steps: [{ click: [195, 733] }, { wait: 4200 }] },
  { name: 'hifz', q: 'p=hifz', steps: [] },
  { name: 'player', q: 'p=player', steps: [] },
  { name: 'qibla', q: 'p=qibla&h=134', steps: [] },
  { name: 'hijri_calendar', q: 'p=hijri', steps: [] },
  { name: 'monthly', q: 'p=monthly', steps: [] },
  { name: 'mosques', q: 'p=mosques', steps: [] },
  { name: 'notification_center', q: 'p=notifications', steps: [] },
  { name: 'settings', q: 'p=settings', steps: [] },
  { name: 'settings_glass', q: 'p=settings', steps: [up(1300), { wait: 600 }] },
  { name: 'zakat', q: 'p=zakat', steps: [
    { click: [330, 267] }, { type: '5400' }, { click: [330, 362] }, { type: '62' },
    { click: [330, 622] }, { type: '60000' }, { click: [330, 718] }, { type: '120000' }, { click: [330, 813] }, { type: '40' },
    { key: 'Tab' }, up(300), { wait: 600 }] },
  { name: 'haramain_imams', q: 'p=haramain', steps: [] },
  { name: 'broadcasts', q: 'p=broadcasts', steps: [{ wait: 800 }] },
  { name: 'rare_recitations', q: 'p=broadcasts', steps: [{ click: [98, 88] }, { wait: 1500 }] },
  // ---- tall, trimmed to the content (the site scrolls them inside a phone)
  { name: 'home', kind: 'long', q: 'p=home&audio=1', steps: [], max: 2600, bottom: 190 },
  { name: 'prayer_times', kind: 'long', q: 'p=home', steps: [{ tab: 'prayer' }], max: 2600, bottom: 120 },
  { name: 'quran', kind: 'long', q: 'p=home', steps: [{ tab: 'quran' }], fixed: 2000, bottom: 120 },
  { name: 'azkar', kind: 'long', q: 'p=home', steps: [{ tab: 'azkar' }], fixed: 2000, bottom: 120 },
];

// ------------------------------------------------------------------ cards
// Posters: title + subtitle + a phone (mode 'phone') or a zoomed crop (mode
// 'zoom', crop in fractions of the screenshot). src = a SHOTS name.
const CARDS = [
  { file: 'home', src: 'home', title: 'يومك يبدأ من هنا', sub: 'الصلاة القادمة، وردك، وكل ما تحتاجه في شاشة واحدة' },
  { file: 'glass', src: 'glass_condensed', title: 'زجاج يتبعك', sub: 'شريط عائم ومشغّل صغير يتقلّصان حين تمرّر، ويعودان حين تعود' },
  { file: 'prayer_times', src: 'prayer_times', title: 'مواقيت الصلاة', sub: 'محسوبة على جهازك من موقعك، تعمل بلا إنترنت، وتسجّل كيف صلّيت' },
  { file: 'qibla', src: 'qibla', title: 'القبلة بدقة', sub: 'بوصلة زجاجية تدور بسلاسة، وتهتزّ لك حين تواجه الكعبة' },
  { file: 'quran', src: 'quran', title: 'المصحف كاملاً', sub: 'بالسور والأجزاء والأحزاب والصفحات، مع خطة ختمة تحسب وردك اليومي' },
  { file: 'reader', src: 'reader', title: 'صفحة المصحف', sub: 'الرسم العثماني بأدوات كل آية، وعنوان سورة بزخرفة المصحف المطبوع' },
  { file: 'reader_green', src: 'reader_green', title: 'مصحف أخضر', sub: 'صفحة مذهّبة بلون المصحف المدني المطبوع، وعنوان سورة يتغيّر شكله معها' },
  { file: 'reader_blue', src: 'reader_blue', title: 'ومصحف أزرق', sub: 'اختر لون الصفحة الذي يريح عينك: فاتح، أو ليلي، أو مصحف أخضر وأزرق' },
  { file: 'which_ayah', src: 'recitation', title: 'سمّع، والتطبيق يتابعك', sub: 'تختفي الكلمات وتظهر كلمةً كلمة وأنت تتلو، وصوتك لا يغادر هاتفك' },
  { file: 'recitation_summary', src: 'recitation_summary', mode: 'zoom', crop: { x: 0.03, y: 0.2, w: 0.94, h: 0.58 }, title: 'مرآة لا حَكَم', sub: 'ملخّص بلا درجات: ما سُمع، وما فات، وما يستحق نظرة أخرى' },
  { file: 'hifz', src: 'hifz', title: 'مكتب الحفظ', sub: 'ما عليك مراجعته اليوم، ومراجعة متباعدة قبل أن تنسى' },
  { file: 'player', src: 'player', title: 'استمع والشاشة مغلقة', sub: 'قرّاء متعددون، وتكرار للحفظ، ومؤقت للنوم، وسرعة تريحك' },
  { file: 'azkar', src: 'azkar', title: 'الأذكار والتسبيح', sub: 'حصن المسلم كاملاً، ومسبحة بقرص دوّار تعدّ معك وتحفظ ما سبّحت' },
  { file: 'wird', src: 'wird', title: 'وردك اليومي', sub: 'أضف أي سورة أو جزء أو ذكر أو تسبيح إلى وردك، وتابعه كل يوم' },
  { file: 'prayer_tools', src: 'prayer_tools', title: 'كل ما حول الصلاة', sub: 'القبلة، جدول الشهر، أقرب المساجد، ووضع السفر' },
  { file: 'notification_center', src: 'notification_center', title: 'تنبيهات على مقاسك', sub: 'أذان أو تنبيه أو صامت لكل صلاة، وتنبيه قبل الأذان وبعد الإقامة' },
  { file: 'glass_settings', src: 'settings_glass', title: 'الزجاج السائل', sub: 'اختر جودته ونمطه وكثافته، أو اجعله مصمتاً ليخفّ على هاتفك' },
  { file: 'home_dark', src: 'home_dark', title: 'ووضع ليلي كامل', sub: 'كل شاشة في التطبيق لها وجهها الليلي، للفجر وقيام الليل' },
  { file: 'haramain_imams', src: 'haramain_imams', title: 'أئمة الحرمين هذا الأسبوع', sub: 'إمام كل صلاة في المسجد الحرام والمسجد النبوي، يتجدد كل أسبوع' },
  { file: 'rare_recitations', src: 'rare_recitations', title: 'تلاوات نادرة', sub: 'تسجيلات قديمة لكبار القرّاء: رفعت، ومصطفى إسماعيل، والمنشاوي، وعبد الباسط' },
  { file: 'broadcasts', src: 'broadcasts', title: 'البثوث والراديو', sub: 'إذاعة القرآن من القاهرة، وعشرات الإذاعات، وقناتا القرآن والسنة' },
  { file: 'zakat', src: 'zakat', title: 'حاسبة الزكاة', sub: 'نصاب الذهب أو الفضة، على كل ما تملك' },
  // zoomed
  { file: 'prayer_log', src: 'prayer_log', mode: 'zoom', crop: { x: 0.03, y: 0.5, w: 0.94, h: 0.34 }, title: 'سجّل كيف صلّيتها', sub: 'في المسجد، أو جماعةً، أو منفرداً، أو قضاءً، بضغطة على كل صلاة' },
  { file: 'azkar_cards', src: 'azkar_cards', mode: 'zoom', crop: { x: 0.04, y: 0.58, w: 0.92, h: 0.26 }, title: 'أضفه لوردك بضغطة', sub: 'من أي باب أذكار أو سورة أو جزء أو تسبيح، يصبح جزءاً من وردك' },
  { file: 'hijri_calendar', src: 'hijri_calendar', mode: 'zoom', crop: { x: 0.03, y: 0.045, w: 0.94, h: 0.54 }, title: 'الأيام لها علامات', sub: 'الاثنين والخميس، والأيام البيض، والأعياد، معلَّمة في تقويمك' },
  { file: 'quran_index', src: 'quran_index', mode: 'zoom', crop: { x: 0.03, y: 0.47, w: 0.94, h: 0.36 }, title: 'ابحث كيفما تحفظ', sub: 'بالسورة، أو الجزء، أو الحزب، أو رقم الصفحة' },
];

// ------------------------------------------------------------- utilities
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const py = (...args) => execFileSync('python3', ['-I', IMG, ...args], { encoding: 'utf8' }).trim();
const sane = (png) => spawnSync('python3', ['-I', IMG, 'sane', png]).status === 0;
const want = (name) => !ONLY || ONLY.includes(name);
const rawPath = (s) => path.join(RAW, (s.kind === 'long' ? 'long_' : '') + s.name + '.png');
const log = (...a) => console.log(...a);

function serve() {
  const types = { '.html': 'text/html', '.js': 'text/javascript', '.mjs': 'text/javascript', '.json': 'application/json', '.wasm': 'application/wasm', '.css': 'text/css', '.png': 'image/png', '.ttf': 'font/ttf', '.otf': 'font/otf', '.woff2': 'font/woff2', '.ico': 'image/x-icon', '.map': 'application/json', '.txt': 'text/plain', '.bin': 'application/octet-stream' };
  const server = http.createServer((req, res) => {
    let p = decodeURIComponent(req.url.split('?')[0]);
    if (p.endsWith('/')) p += 'index.html';
    const f = path.join(BUILD, p);
    if (!f.startsWith(BUILD) || !fs.existsSync(f) || fs.statSync(f).isDirectory()) { res.writeHead(404); res.end(); return; }
    res.writeHead(200, { 'content-type': types[path.extname(f)] || 'application/octet-stream', 'cache-control': 'no-store' });
    fs.createReadStream(f).pipe(res);
  });
  return new Promise((ok) => server.listen(PORT, '127.0.0.1', () => ok(server)));
}

function build() {
  const flutter = process.env.FLUTTER || 'flutter';
  log('building tool/web_check/site_preview.dart ...');
  const r = spawnSync(flutter, ['build', 'web', '--release', '--no-tree-shake-icons', '--no-web-resources-cdn', '--no-wasm-dry-run',
    '-t', 'tool/web_check/site_preview.dart', '--output', 'build/web_site'], { cwd: ROOT, stdio: 'inherit', env: { ...process.env, CI: 'true' } });
  if (r.status !== 0) throw new Error('flutter build failed');
}

// ----------------------------------------------------------- one phone shot
// Wait until two frames in a row look the same: the splash reveal, the lazily
// loaded cards and the page transitions all finish at their own pace, and a fixed
// delay is either too short on a busy machine or wasteful on a quiet one.
// (The slow mesh background moves a little, hence a threshold, not equality.)
async function settle(page, tag) {
  let prev = null, stable = 0;
  for (let i = 0; i < 16; i++) {
    await page.waitForTimeout(700);
    const f = path.join(RAW, `_settle_${tag}_${i % 2}.png`);
    await page.screenshot({ path: f, scale: 'css' });
    if (prev) {
      const d = +py("diff", prev, f); if (process.env.DEBUG_SETTLE) log("   settle", tag, i, d);
      if (d < 0.9) { if (++stable >= 2) break; } else stable = 0;
    }
    prev = f;
  }
  for (const k of [0, 1]) fs.rmSync(path.join(RAW, `_settle_${tag}_${k}.png`), { force: true });
}

async function runShot(browser, s, height, attempt) {
  const dark = !!s.dark;
  const ctx = await browser.newContext({
    viewport: { width: VW, height }, deviceScaleFactor: DSF, locale: 'ar', timezoneId: TZ,
    colorScheme: dark ? 'dark' : 'light', reducedMotion: 'no-preference',
  });
  try {
    const prefs = { ...PREFS, 'flutter.theme_mode': JSON.stringify(dark ? 'ThemeMode.dark' : 'ThemeMode.light'), 'flutter.app_locale': JSON.stringify('ar') };
    await ctx.addInitScript((p) => {
      try { if (!sessionStorage.getItem('seeded')) { for (const k of Object.keys(p)) localStorage.setItem(k, p[k]); sessionStorage.setItem('seeded', '1'); } } catch (_) {}
    }, prefs);
    const page = await ctx.newPage();
    await page.clock.setFixedTime(NOW);
    const errors = [];
    page.on('pageerror', (e) => errors.push(String(e).slice(0, 200)));
    await page.goto(`http://127.0.0.1:${PORT}/?${s.q}`, { waitUntil: 'load' });
    await page.waitForTimeout(4500 + 2000 * attempt);
    await settle(page, s.name);
    const tabY = height - 51;
    for (const st of s.steps || []) {
      if (st.wait) await page.waitForTimeout(st.wait);
      if (st.tab) { await page.mouse.click(TAB_X[st.tab], tabY); await page.waitForTimeout(1600); }
      if (st.click) { await page.mouse.click(st.click[0], st.click[1]); await page.waitForTimeout(900); }
      if (st.type) { await page.keyboard.type(st.type, { delay: 40 }); await page.waitForTimeout(500); }
      if (st.key) await page.keyboard.press(st.key);
      if (st.swipe) {
        // Finger moves up by dy (list scrolls down); a negative dy moves it down.
        const [x, y, dy] = st.swipe;
        const dir = dy < 0 ? -1 : 1;
        let left = Math.abs(dy);
        while (left > 0) {
          const d = Math.min(left, 420);
          const y0 = dir > 0 ? y : y - 160;
          await page.mouse.move(x, y0); await page.mouse.down();
          await page.mouse.move(x, y0 - dir * d, { steps: 10 }); await page.mouse.up();
          await page.waitForTimeout(450);
          left -= d;
        }
        await page.waitForTimeout(900);
      }
    }
    if (!s.noSettle) await settle(page, s.name);
    const out = rawPath(s);
    fs.mkdirSync(RAW, { recursive: true });
    await page.screenshot({ path: out });
    return { out, errors };
  } finally {
    await ctx.close();
  }
}

async function takeShot(browser, s) {
  let lastErr;
  for (let attempt = 0; attempt < 3; attempt++) {
    try {
      let height = s.vh || VH;
      if (s.kind === 'long') {
        if (s.fixed) height = s.fixed;
        else {
          const probe = await runShot(browser, { ...s, name: s.name + '_probe' }, s.max, attempt);
          const end = +py('end', probe.out, String(DSF), '70', String(s.bottom));
          height = Math.min(s.max, end + s.bottom + 8);
          log(`  ${s.name} long: content ends at ${end}px -> ${height}px tall`);
        }
      }
      const r = await runShot(browser, s, height, attempt);
      if (!sane(r.out)) throw new Error('blank or splash-only frame');
      const fatal = r.errors.filter((e) => !/User-Agent|net::ERR/.test(e));
      if (fatal.length) log('  page errors in', s.name, fatal.join(' | '));
      return r.out;
    } catch (e) {
      lastErr = e;
      log(`  ${s.name}: attempt ${attempt + 1} failed (${e.message})`);
    }
  }
  throw lastErr;
}

function publishShot(s, png) {
  const dir = path.join(ASSETS, s.kind === 'long' ? 'long' : 'screens');
  const dst = path.join(dir, s.name + '.webp');
  const q = s.kind === 'long' ? '80' : '82';
  let dims;
  if (s.raw) return;
  if (DRY) { dims = '?'; } else { fs.mkdirSync(dir, { recursive: true }); dims = py('webp', png, dst, q); }
  const kb = DRY ? 0 : Math.round(fs.statSync(dst).size / 1024);
  log(`  ${s.kind === 'long' ? 'long' : 'screen'}/${s.name}.webp  ${dims.replace(' ', 'x')}  ${kb} KB`);
}

async function pool(items, worker) {
  const queue = items.slice();
  const results = [];
  const run = async () => {
    const browser = await chromium.launch({ args: ['--no-sandbox', '--use-gl=swiftshader', '--enable-unsafe-swiftshader', '--hide-scrollbars'] });
    try { while (queue.length) { const it = queue.shift(); try { results.push(await worker(browser, it)); } catch (e) { log(`FAILED ${it.name || it.file}: ${e.message}`); results.push(null); } } }
    finally { await browser.close(); }
  };
  await Promise.all(Array.from({ length: Math.min(JOBS, items.length) }, run));
  return results;
}

// -------------------------------------------------------------------- cards
async function makeCards(list) {
  const browser = await chromium.launch({ args: ['--no-sandbox'] });
  const page = await (await browser.newContext({ viewport: { width: 1080, height: 1920 }, deviceScaleFactor: 1 })).newPage();
  const tpl = fs.readFileSync(path.join(__dirname, 'site_card.html'), 'utf8');
  await page.route('http://card.local/**', (route) => {
    const u = new URL(route.request().url());
    if (u.pathname === '/card.html') return route.fulfill({ contentType: 'text/html', body: tpl });
    const f = path.join(ROOT, u.pathname);
    if (f.startsWith(ROOT) && fs.existsSync(f)) return route.fulfill({ body: fs.readFileSync(f), contentType: 'font/ttf', headers: { 'access-control-allow-origin': '*' } });
    return route.fulfill({ status: 404 });
  });
  await page.goto('http://card.local/card.html', { waitUntil: 'load' });
  await page.evaluate(() => document.fonts.ready);
  fs.mkdirSync(path.join(RAW, 'cards'), { recursive: true });
  for (const c of list) {
    const shot = SHOTS.find((s) => s.name === c.src && s.kind !== 'long');
    const png = rawPath(shot);
    if (!fs.existsSync(png)) { log(`  card ${c.file}: missing ${png}, skipped`); continue; }
    const data = 'data:image/png;base64,' + fs.readFileSync(png).toString('base64');
    await page.evaluate(async ({ c, data }) => {
      document.getElementById('title').textContent = c.title;
      document.getElementById('sub').textContent = c.sub;
      document.body.dataset.mode = c.mode || 'phone';
      const img = document.getElementById(c.mode === 'zoom' ? 'zoomShot' : 'shot');
      await new Promise((ok) => { img.onload = ok; img.onerror = ok; img.src = data; if (img.complete && img.naturalWidth) ok(); });
      if (c.mode === 'zoom') {
        const box = document.getElementById('zoom');
        const nw = img.naturalWidth, nh = img.naturalHeight;
        const scale = box.clientWidth / (c.crop.w * nw);
        box.style.height = Math.round(c.crop.h * nh * scale) + 'px';
        img.style.width = nw + 'px';
        img.style.transform = `scale(${scale}) translate(${-c.crop.x * nw}px, ${-c.crop.y * nh}px)`;
      }
    }, { c, data });
    await page.waitForTimeout(250);
    const big = path.join(RAW, 'cards', c.file + '.png');
    await page.screenshot({ path: big });
    if (DRY) continue;
    const dst = path.join(ASSETS, 'cards', c.file + '.webp');
    fs.mkdirSync(path.dirname(dst), { recursive: true });
    const dims = py('webp', big, dst, '80', '720x1280');
    if (c.file === 'home') py('jpg', big, path.join(ASSETS, 'cards', 'home.jpg'), '84');
    log(`  cards/${c.file}.webp  ${dims.replace(' ', 'x')}  ${Math.round(fs.statSync(dst).size / 1024)} KB`);
  }
  await browser.close();
}

// ------------------------------------------- keep index.html's sizes honest
function patchHtml() {
  const file = path.join(DOCS, 'index.html');
  let html = fs.readFileSync(file, 'utf8');
  let changed = 0;
  html = html.replace(/(<img\b[^>]*?src="assets\/(screens|long)\/(\w+)\.webp"[^>]*?)width="\d+" height="\d+"/g, (m, head, dir, name) => {
    const f = path.join(ASSETS, dir, name + '.webp');
    if (!fs.existsSync(f)) return m;
    const [w, h] = webpSize(f);
    const next = `${head}width="${w}" height="${h}"`;
    if (next !== m) changed++;
    return next;
  });
  if (changed && !DRY) fs.writeFileSync(file, html);
  log(`index.html: ${changed} image size attribute(s) updated`);
}

function webpSize(f) {
  const out = execFileSync('python3', ['-I', '-c', 'import sys;from PIL import Image;print(*Image.open(sys.argv[1]).size)', f], { encoding: 'utf8' }).trim();
  return out.split(' ');
}

// --------------------------------------------------------------------- main
(async () => {
  fs.mkdirSync(RAW, { recursive: true });
  if (flag('build') || !fs.existsSync(path.join(BUILD, 'main.dart.js'))) build();
  const server = await serve();
  const t0 = Date.now();
  try {
    if (!flag('cards-only')) {
      const shots = SHOTS.filter((s) => want(s.name) || want((s.kind === 'long' ? 'long_' : '') + s.name));
      log(`${shots.length} phone shots, ${JOBS} at a time`);
      await pool(shots, async (browser, s) => { const png = await takeShot(browser, s); publishShot(s, png); });
    }
    if (!flag('skip-cards')) {
      const cards = CARDS.filter((c) => want(c.file) || want('card_' + c.file));
      log(`${cards.length} cards`);
      await makeCards(cards);
    }
    patchHtml();
  } finally {
    server.close();
  }
  log(`done in ${Math.round((Date.now() - t0) / 1000)} s`);
})().catch((e) => { console.error(e); process.exit(1); });
