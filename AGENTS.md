# Islamic App — Agent Guide

This file is the source of truth for Cursor, Claude Code, and other AI agents.
Write code, docs, and replies in **English**. UI copy may stay Arabic/English via `app_localizations.dart`.

GitHub repo: https://github.com/if12is/islamic-app (account **if12is**, not if13is).
Remote: `git@github.com:if12is/islamic-app.git` (SSH). HTTPS push needs a token.

## What this app is

Flutter Islamic mobile app: prayer times, Quran, Azkar/Tasbeeh, Qibla, settings, onboarding.
Stack: latest stable Flutter / Dart, Riverpod, Dio (via SecureHttpClient), Hive, Material 3, RTL Arabic.

Offline-first is a hard rule now: prayer times are calculated on device (`adhan`), the full
Quran text ships with the app (`quran`), the full Hisn al-Muslim ships as an asset, and all
fonts are bundled (Cairo for UI, ReemKufi for headings, AmiriQuran / ScheherazadeNew for the
Mushaf). The network is used only for tafsir and recitation audio.

Package name: `islamic_app` (`pubspec.yaml`).
Android applicationId: `com.if12is.fajr` (Kotlin namespace stays `com.islamicapp.islamic_app`). The Google Play edition (`FAJR_STORE=play`) is `com.if12is.alfajr`, because `com.if12is.fajr` was already taken on Play.
App version: `version:` in `pubspec.yaml` (`1.0.0+1` = name `1.0.0`, build `1`).

## How to run during development

Flutter is required (`flutter` must be on PATH). This machine can use:

```bash
export PATH="$HOME/flutter/bin:$PATH"
flutter --version   # expect latest stable
```

Then from the project root (`islamic-app/`):

```bash
flutter pub get
flutter devices
flutter run
```

Useful variants:

```bash
flutter run -d chrome          # web (quick UI checks)
flutter run -d macos           # desktop
flutter run --release          # closer to the CI APK
r                               # hot reload while flutter run is active
R                               # hot restart
flutter analyze
flutter test
```

In Cursor: Run and Debug → **Islamic App**. Device/emulator must be running (Android emulator, iOS Simulator, Chrome, or a USB phone with USB debugging).

Do not commit `build/`, `.dart_tool/`, or secrets.

## Project structure

```
islamic-app/
├── lib/
│   ├── main.dart                          # Entry: Hive/Dio init, ProviderScope, IslamicApp
│   ├── core/                              # Shared app infrastructure
│   │   ├── constants/app_constants.dart   # API URLs, cache TTLs, storage keys, Kaaba coords
│   │   ├── localization/app_localizations.dart
│   │   ├── models/notification_preferences.dart  # alert modes + reminder settings
│   │   ├── routing/app_router.dart        # go_router stub (Home currently uses IndexedStack)
│   │   ├── services/                      # Hive, prayer calculation + settings store, Hijri
│   │   │                                  # service, notification service/scheduler/router,
│   │   │                                  # Azkar JSON, startup sync
│   │   ├── theme/                         # Material 3 light/dark + design tokens
│   │   ├── utils/failure.dart             # Either<Failure, T> error types
│   │   └── widgets/custom_loader.dart
│   ├── features/                          # Feature-first modules
│   │   ├── onboarding/                    # Splash + first-launch onboarding
│   │   ├── home/                          # Dashboard + bottom nav host
│   │   ├── prayer_times/                  # Full clean architecture + Qibla widget
│   │   ├── quran/                         # Offline Mushaf, reader, tafsir, bookmarks, notes,
│   │   │                                  # verse audio (background + repeat + sleep timer)
│   │   ├── azkar/                         # Categories, details, Tasbeeh (local JSON)
│   │   └── settings/                      # Theme, locale, prayer method
│   └── shared/providers/app_providers.dart  # Theme, locale, first-launch, location
├── assets/data/azkar.json
├── assets/fonts/Cairo-Variable.ttf
├── android/ ios/ web/ macos/ linux/ windows/
├── .github/workflows/android-apk.yml      # CI APK + GitHub Releases
└── scripts/release.sh                     # Opt-in versioned release from CLI
```

### Feature layout (Clean Architecture)

When a feature has a domain/data layer, keep this shape:

```
lib/features/<name>/
  domain/     entities, repository interfaces, use cases  (no Flutter/Dio/Hive)
  data/       models, remote/local datasources, repository impl
  presentation/  pages, widgets, Riverpod providers
```

`prayer_times` is the reference implementation. Other features may still be presentation-heavy; when you add logic, follow this split.

### Runtime flow

1. `main.dart` → `AppServices.initialize()` (Hive + notifications + time zones) → `JustAudioBackground.init()` → theme/locale prefs → background `runStartupSync()` → `NotificationScheduler.refresh()`.
2. `IslamicApp` shows `SplashScreen`, which for a returning user builds `HomePage` *underneath* the logo and
   reveals it (the logo pops, a soft window opens onto the app, the glass bar materializes last —
   `SplashTimeline`); a first launch goes to onboarding. During Ramadan the splash
   plays a seasonal intro once a day (`SeasonalIntroService` decides, `SeasonalIntroScreen` plays it);
   any failure or timeout falls straight through to the app. `HomePage(startupGate:)` holds notification
   taps and the update prompt until the reveal is over.
3. `HomePage` is a `GlassScaffold` over an `IndexedStack`, with a floating glass `ShellTabBar` (five
   icon + label tabs, a lifted lens for the selected one, a round **search** button at the trailing end that opens
   `ShellSearchSheet`) and, while audio is loaded, the glass `MiniPlayer` above it. Scrolling a tab down condenses the bar into the selected tab's circle with the mini-player beside it (`GlassTabBar.minimizable`, fed by one `NotificationListener` in `HomePage`); scrolling up, the top, a tab change or a new track restores it. Tab indices stay logical
   (0 dashboard, 1 Quran, 2 azkar, 3 wird, 4 prayer times). Qibla opens from the dashboard. Settings is pushed.
4. Data sources: prayer times calculated locally by `PrayerCalculationService` (Aladhan is a fallback only); Quran text, pages, and juz from the bundled `quran` package; tafsir from AlQuran Cloud (cached in Hive for good); verse audio from `cdn.islamic.network`; Azkar from bundled JSON + GitHub JSON.

### Azkar sources (HadeethEnc)

A dhikr card shows «رواه مسلم · صحيح» and opens «مصدر الذكر وشرحه» for items mapped in
`tool/data/azkar_hadith_map.json` (`<chapter id>:<item id>` → hadith id, relation `same context` |
`wording only`, a hash of the text and count, a reason). The map is reviewed by hand: the whole dhikr
must be in the hadith, the grade صحيح or حسن, the repeat count must not differ, and an existing
`reference` must agree. `tool/sync_azkar_sources.py --ar … --en …` copies the database fields
verbatim into `assets/data/azkar_sources.json` and writes `docs/AZKAR_SOURCES_REVIEW.md`; never edit
either by hand, and never type a grade or attribution from memory. If a dhikr's text changes, its
hash no longer matches and the line disappears until it is reviewed again.

### Design system (read this before touching any screen)

`lib/core/theme/design_tokens.dart` is the only place a colour may be declared. `AppTokens` is a
`ThemeExtension`; read it with `context.tokens`, never `Color(0x…)` — `test/design_system_test.dart`
fails the build if a new literal appears outside the allowlist. `AppTheme.from(tokens)` builds both
themes, and `SeasonalTheme.dress(tokens, event)` returns a modified copy for Ramadan and the Eids,
which is why a season reaches every screen without any screen knowing about it.

The rule the palette rests on: **green is the identity, gold is the accent.** Gold is for the live
element, the hero card, and the one primary button on a screen. Text on gold is `tokens.onGold`
(deep green ink) — white on gold fails contrast and the test enforces it.

Shared components live in `lib/core/widgets/`: `AppScaffold` (wash + RTL + nav clearance),
`MeshBackground`, `AppCard`, `HeroCard`, `ProgressCard`, `AppListRow`, `SectionHeader`,
`PillSelector`, `ArcGauge`, `StoryRail`, `AyahBlock`, `HintPill`, `GhostIconButton`,
`GlassContainer`. Build a screen out of these rather than a fresh `Container` — see them all in
Settings → **معرض المكوّنات** (`DesignGalleryPage`), where the mood and season can be switched live.

Spacing, radii, shadows and motion come from `AppSpacing`, `AppRadii`, `AppShadows`, `AppMotion`.
Separate with space and elevation, not with borders.

### Seasonal themes

Five themes: Ramadan, the last ten nights, Eid al-Fitr, the first ten of Dhul-Hijjah (with an Arafah
variant on the 9th) and Eid al-Adha + Tashreeq (`SeasonalEvent`). Mawlid, Isra' and Mi'raj and
mid-Sha'ban get **no** decoration or reminder; the Hijri calendar lists them with «مختلف فيه».

- **Calendar:** `SeasonalResolver` (`core/services/seasonal_theme.dart`) reads the user's own Hijri
  calendar (with the ±day adjustment — never Makkah's), and rolls the day over at the **local
  maghrib** (18:00 until a location is known), so the night of 21 Ramadan, the takbir night and the
  eve of Arafah are dressed on their own night.
- **Choice:** `SeasonalSettings` (`seasonal_settings.dart`, prefs `seasonal_*`) — *Automatic*
  (default), *Pinned* (any theme, any time of year) or *Off*. Precedence: Off > guest visit > Pinned >
  Automatic. A pinned user is asked once per season whether to wear the real one "during its days
  only" (`SeasonalPromptHost`). The old `seasonal_preview_event` pref migrates to Pinned. Providers:
  `seasonalSettingsProvider`, `seasonalStateProvider` (what is worn), `seasonalCalendarProvider`.
  A pinned theme worn off its own days shows the greeting only: no day counters, no date-bound cards.
- **Palettes:** `core/theme/design_seasons.dart` — light and dark per season, repainting ground,
  surfaces, ink and accent (night-indigo for Ramadan, brown-black for Adha). `SeasonalTheme.dress`
  applies them; the brand green is never touched. `test/design_system_test.dart` measures every
  season × mode.
- **Ornament:** drawn, not shipped. `seasonal_ornaments.dart` (lanterns, crescents, bunting, tents…),
  recorded once into a `ui.Picture`. **One** shared clock (`SeasonalDecorScope`, on the app's `AmbientClock`) drives
  everything and stops under reduce-motion, solid glass quality, the "animated decoration" switch, a
  backgrounded app, or no season. No `MaskFilter.blur`, no layers in the loop. `SeasonalDecor`
  paints the strip along the top of every page; there is no bottom band.
- **Banner:** a *hybrid* — the season's real photograph (`ramadan`, `night`, `eid`, `dunes`), a tint
  in the season's colours, drawn ornaments (`seasonal_banner_art.dart`) and a text scrim.
  `test/seasonal_banner_contrast_test.dart` lays those layers over the real pictures and measures the
  text. `SeasonalHeroArt` is used only for onboarding.
- **Cards:** `SeasonalCardsSection` (`features/home/.../seasonal_cards.dart`) picks the cards for the
  state; the optional ones (Sha'ban countdown, Ashura, white days, six of Shawwal, Friday) are off by
  default and switched on under Settings → Seasonal look.
- **Texts:** every dua/hadith/takbir/ruling is in `core/services/seasonal_content.dart`, generated
  from `test/fixtures/seasonal_texts_verified.json` by `tool/sync_seasonal_content.py <json>`. Only
  `include` / `include-without-attribution` items; the latter are labelled (a Companion's report, a
  scholar's position, «يُستحب») and never printed as «قال النبي ﷺ». Verses are read by surah:ayah from
  `QuranLocalService`, never retyped. `test/seasonal_texts_test.dart` enforces all of it.
- **Preview:** the web harness (`tool/web_check/site_preview.dart`) takes `h=M-D&ht=HH:MM`,
  `season=`, `mode=`, `dark=1`, `lang=en`, `chips=1`, `p=seasonal|prayertab`.

All decoration is `IgnorePointer`, sits *behind* the page content, and stops dead when
`MediaQuery.disableAnimationsOf` is true.

Icons come from two places, and mixing them at the same size is what makes a screen look
assembled from parts:

- **UI icons** — `IslamicIcon` / `AppIcon` / `AppIconBadge` (`core/widgets/islamic_icon.dart`),
  backed by bundled Tabler SVGs in `assets/icons/` (MIT, licence file alongside). One stroke
  weight, one grid. Use these anywhere an icon labels a control.
- **Decorative motifs** — `Motif` / `MotifPainter` (`core/widgets/motif_icon.dart`): Kaaba, mosque,
  misbaha, rub' el hizb and the rest, drawn as paths for hero cards, the onboarding backdrop and
  seasonal decoration. Use them large; never as a 20px control icon.

Neither fetches anything at run time — an app that promises to work offline must not download its
own icons.

### Adhan sounds

The bundled recordings live **twice**: in `android/app/src/main/res/raw/` for the
notification channels (a channel's sound is frozen when the channel is created, hence one channel
per sound) and in `assets/audio/` so Dart can play them. A raw resource is not reachable from
Flutter, and the in-app preview has to be. `AdhanPreviewPlayer` plays the file directly through
`just_audio` — never by posting a notification and hoping the channel sounds it, which is silent in
the foreground and impossible for a sound the OS owns.

### Seasonal artwork

`SeasonalHeroArt` (`core/widgets/seasonal_art.dart`) is the big illustration: an arabesque rosette,
a mosque skyline with lit windows and crescent finials, and lanterns swinging on cords. It is drawn
rather than photographed — a photo is somebody's mosque, a silhouette is everyone's, and it
recolours itself per season (the dashboard cards, by contrast, now do use photographs: see below). It carries the onboarding when a season is on, and fills
`SeasonalBanner`. `CardCorners` adds the four quarter-rosettes to a card (`AppCard(corners: true)`),
used where a card holds revelation.

### Card photographs

The large dashboard cards (`LastReadCard`, `AyahOfDayCard`, the azkar and Haramain `HeroCard`s and
`SeasonalBanner`) lie on real photographs instead of drawn ornaments. They live in
`assets/images/cards/` (nine WebP files, 900x450 and about 400 KB in all), are named by subject through
the `CardPhoto` enum, and are painted by `PhotoCardBackground` (`core/widgets/photo_card_background.dart`):
the picture decoded at card width, a deep scrim, light text, and the card's own gradient as the fallback if
the file will not load. Small cards stay drawn. Every file is free-licensed (CC0 or CC BY, from Wikimedia
Commons) and credited in `assets/images/cards/CREDITS.md` and Settings -> Photo credits
(`core/widgets/photo_credits.dart`); adding or swapping one means updating both and `kPhotoCredits`.
`test/photo_card_test.dart` checks sizes, credits parity, and measures the white-text contrast the scrim
leaves on each picture (4.5:1), so retune `CardPhoto.scrim` rather than hand-tuning a card.

### Reciter artwork

The media notification and lock screen show the reciter's photograph with the app's mark as a badge
(`core/services/reciter_artwork.dart`), composed on the device with `dart:ui` and cached once per
reciter; anyone without a photograph keeps `quran_cover.png`. `ReciterArtwork.photoByVoice` is the only
id-to-photograph map (never match by name). Photographs live in `assets/images/reciters/`, only from
Wikimedia Commons under CC0, public domain, CC BY, CC BY-SA or GODL-India, with identity confirmed from the file page,
credited in its `CREDITS.md` and `kReciterPhotoCredits`; `test/reciter_artwork_test.dart` keeps them in
step. Raise `ReciterArtwork.version` when a shipped photograph or the badge changes.

### Share cards

A verse, a dhikr, the imsakiya and an ayah video frame are all drawn by one engine in
`lib/core/share/` (`ShareCard`, `ShareStyle`, `ShareBackground`, the background picker and the
options sheet, `ShareStudio`), with 27 bundled photographs in `assets/images/share/`. A surface supplies
the content; the user's last choices are remembered per surface. **Read `docs/SHARE_CARDS.md` before
touching one.** Photos are credited in `assets/images/share/CREDITS.md` and Settings -> Photo credits;
`kSharePhotos` and the WebP files are generated by `scripts/gen_share_photo_catalogue.py` and
`scripts/build_share_photos.py`.

### Layout safety

`test/layout_overflow_test.dart` renders every shared component at 320px with 1.3× text in both
directions and fails on a single overflowed pixel. Fixed heights are the usual cause — prefer a
`ConstrainedBox(minHeight:)`, an `Expanded` bar, or a `FittedBox` over a `SizedBox(height:)` that a
font metric can outgrow.

### Typography

Three faces, three jobs, and they are not interchangeable: `ReemKufi` for titles
(`AppTextStyles.display`), `Cairo` for ordinary text (`AppTextStyles.body`), and `AmiriQuran`
for revelation (`AppTextStyles.quran`). All three are bundled — never reach for `google_fonts`,
which downloads at runtime and breaks offline.

Quranic text inside azkar and du'a is detected, not guessed: `QuranTextDetector` matches a line
against the whole normalized Mushaf and `ArabicTextBlock` renders the matched runs in the Mushaf
face inside a tinted frame. Use `ArabicTextBlock` for any text that may mix the two.

### Glass surfaces

The app is dressed in **Liquid Glass** through `liquid_glass_widgets`: refractive glass for the
floating chrome (bars, buttons, sheets, dialogs, menus, the mini-player), flat translucent cards for
everything that scrolls, over a living `MeshBackground`. **Read `docs/GLASS_DESIGN.md` before touching a
screen** — it has the visual language, the catalogue of shared widgets (`AppGlassButton`, `AppIconButton`,
`AppSheet`, `AppDialog`, `AppToast`, `AppMenuButton`, `AppSwitch`/`AppSwitchTile`, `AppSlider`, `AppChip`,
`AppSettingsSection`, `PillSelector`, …), the do/don't list and the Playwright testing recipe. Pages use the
shared widgets, not the package; never nest refractive glass in glass; pad scrollables with
`AppScaffold.scrollPaddingOf(context)`. The user's choices (quality auto/premium/standard/solid, style,
intensity, reduce transparency) live in `glassSettingsProvider` and are edited by
`GlassStyleSettingsSection`. `GlassContainer` is now a thin wrapper over the package's container.

### Theme default and refresh rate

Light is the default theme; a stored choice of dark is kept. On Android the app asks for the
screen's fastest refresh rate at its resolution (`DisplayChannel.kt`, `DisplayService`), and a
screen above 60 Hz offers 60 instead (`RefreshRateCard` inside the glass settings section). The
same channel tells Android 12+ the app's own night mode, so `values-night-v31` paints the
launch window of someone who chose dark.

### Localization extras

Do not add strings to the 2,900-line `app_localizations.dart`. Add them, in both languages with
unique keys, to `lib/core/localization/extra/strings_{home,prayer,quran,hifz,azkar,misc}.dart`
(`kEn…`/`kAr…`); they are merged once at start-up and a duplicate key asserts in debug.
`test/localization_keys_test.dart` checks the parity.

### Location naming

`NearestCityService` bundles ~3,200 places (`assets/data/cities.json`, built by
`scripts/build_cities.py` + `scripts/finalize_cities.py` from GeoNames) with their governorate
and country in Arabic and English. `LocationService.describe` asks it first and the platform
geocoder second — the table is the only source that answers offline, on the web, and on devices
with no geocoding backend, and it answers at city level ("دمنهور، البحيرة، مصر") rather than
street level. Never show raw coordinates in the UI; if the table returns null (>120 km from any
known place) fall back to the geocoder, then to the stored label.

### Recitation check (experimental)

Listening is done by [Tilawa](https://github.com/yazinsai/tilawa) (`@tilawa/core` 2.5.1 with the v3 models, code and
weights MIT), an on-device streaming engine that follows the reciter word by word and flags memorisation
slips (wrong / missed / extra word, skipped passage). It is JavaScript, so `TilawaEngine`
(`data/services/tilawa_engine.dart`) runs it in a hidden `WebView` that the page keeps in its tree;
the page is loaded with base URL `https://tilawa.dev/` so it is a secure context (the microphone needs one)
and same-origin with the model files. The bundle is `assets/tilawa/host.js`, **generated** from
`tool/tilawa` (`cd tool/tilawa && npm install && npm run build`); do not hand-edit it. Bump
`@tilawa/core` and `onnxruntime-web` together there (ORT's version picks the wasm path on tilawa.dev).
Messages cross the `TilawaChannel` JavaScript channel as JSON and are parsed by `TilawaEvent.parse`
(`domain/entities/tilawa_event.dart`); `PassageProgress` (pure Dart, unit-tested) turns them into per-word
status. Audio is captured and recognised in the WebView and never uploaded. Nothing downloads quietly: on
first use the page asks Full or Lite, then `TilawaStore` fetches that tier's files once (shared ORT `jsep`
wasm + mjs + reference ≈ 37 MB, plus the model: lite ≈ 25 MB, full ≈ 68 MB) from tilawa.dev into the app support folder, sha256-checked, under the same layout
as `https://tilawa.dev/v3/`. `TilawaServer` then serves that folder and the page from `http://127.0.0.1:<port>`
(a secure context, so the microphone works; Android cleartext is allowed for loopback only, iOS via
`NSAllowsLocalNetworking`), and the listener runs with `assetBase` pointing at it, so it works fully offline.
File names and sizes in `TilawaStore.files` must match the published ones; update them when bumping
`@tilawa/core`/`onnxruntime-web` (the `ortVersion` constant too).
Android still needs the OS `RECORD_AUDIO` grant, which `TilawaEngine.start` obtains through `record`.
How slips are shown was tuned on real recitations (Alafasy/Husary/Minshawy An-Nas, spliced and with noise):
`host.js` confirms on the next word at `minConfidence 0.6` (measured with the v3 models on 138 takes: no false warning,
74 of 90 slips, shown in about 2 s; see the comment there), and `PassageProgress` colours words from the engine's *span* only for locked positions
at confidence >= 0.7, turns a word green only two words behind the span end, shows only *confirmed* mistakes, and
shows words the reciter moved past unheard as "not heard clearly" instead of correct. `test/tilawa_replay_test.dart`
replays captured engine traces (`test/fixtures/tilawa`) through it. The engine misses an omission at the very end
of an ayah, and a repeated ending (like "الناس" in An-Nas) can be matched to the wrong place.
Only hifz slips are detected, not tajweed, and the screen says so. Never use the 0.x models (NPL-1.2,
non-commercial). Web / desktop have no WebView here, so the page shows "unavailable" there.

**Where it happens.** Reciting is a mode of the Mushaf page, not a page of its own: `SurahReaderPage` owns a
`RecitationSession` (`presentation/controllers/`), swaps its toolbar for `RecitationBar`, and wraps each paragraph in
a `RecitationLayer`, which *paints* covers and tints over the text. Never hide a word by changing its style: a surah is
one paragraph, and that lays all of it out again on every word. The verse menu, the toolbar and memorisation items all
open it (`SurahReaderPage(recite: …)`). `RecitationPage` stays for "which verse is this?" and for the other readings,
because the engine knows the Hafs text only.

`telemetry: false` in `host.js` is a promise, not a preference: the library reports usage counts by default since 2.3,
and the app says nothing leaves the phone. `test/tilawa_store_upgrade_test.dart` fails if it goes. The wording is
"check this word", never "wrong": the engine errs, and this is the Quran. The native Android SDK
(`dev.tilawa:tilawa-android`) was looked at and left: it adds 38 MB per ABI and runs its engine in an interpreter.

### Dua library and shareable cards

`assets/data/duas.json` is the dua library behind **مكتبة الأدعية** (Azkar tab → `DuaShareLibraryPage`). It stores
*ids and shelves*, not copies: `hisn:<chapter>:<item>` points into `azkar.json` (text and count come from there),
`quran:<surah>:<from>[-<to>]` is only a verse range plus optional word offsets (`startWord`/`endWord`; the words are read from
`QuranLocalService`, never retyped), and `sunnah:<slug>` carries the few authentic duas the Hisn does not have, with
a collection+number reference and a `grade` of `sahih`/`hasan`. `DuaCatalog.build` (pure Dart) merges the three and adds the
whole morning/evening chapters as shelves; `test/dua_catalog_test.dart` fails on a missing reference, a dangling id or a Quran
range that does not resolve. Add a dua only after confirming wording, number and grade on a source page.
The reader's own morning/evening card is a list of ids (`ShareSetStore`, key `azkar_share_set_<period>`, carried by the backup's
`azkar_` prefix); no entry means the built-in `AzkarShareSet.period(...)`. `AzkarShareComposePage` edits and shares it.

### Quran data

`QuranLocalService` is the single entry point: text, surah/juz/page indexes, hizb quarters,
sajdah verses, offline search, the verse of the day, and CDN audio URLs. Hizb quarter starts and
the 15 sajdah verses live in the generated `quran_meta_data.dart` — regenerate it rather than
hand-editing. Nothing in it performs I/O, so it is safe to call from the notification scheduler.

### Reading log, khatmah, and wird

`ReadingProgressStore` (Hive) records which Mushaf pages were opened on which day and for how
long; the reader writes to it as the user scrolls. Everything else is derived from that log:
the khatmah plan's progress, the streak and year heat map, and the daily wird card on the
dashboard. Never ask the user to "mark" a page — if they read it, it counts.

"Last read" is one position and moves every time a verse is opened — including from a search.
`ReadingHistoryStore` (`reading_history_v1`, pure list logic, unit-tested) keeps every place read
from as a line that moves forward while it is read. A reader session continues the line it was
opened from (`SurahReaderPage(historyId:)` — "continue", the history sheet, the wird); anything
else starts a new line, so a looked-up verse never drags the khatmah along. One line can be
pinned as the reader's wird: the daily wird's Quran row and `quran:wird` resume it
(`resumeForWird`). `ReadingHistorySheet` is reached from the last-read cards.

### Home-screen widget

`WidgetService` pushes the next prayer, the countdown, today's timetable, and the Hijri date to
`PrayerWidgetProvider` (Kotlin + `res/layout/prayer_widget.xml`) through `home_widget`. It is
refreshed by the same pass that reschedules notifications, so the widget can never drift from
the app.

### Memorisation

`HifzItem` carries its own spaced-repetition schedule (boxes of 1/2/4/7/15/30/60 days); the
review screen only grades, it never computes intervals inline. `HifzVerseView` handles the
progressive masking.

### Notifications

`NotificationService` owns channels, permissions, and exact scheduling; it schedules whatever it
is handed. `NotificationPlanner` (pure, unit-tested) turns `NotificationPreferences` plus the
calculated week into a list of `ScheduledNotification`s, and `NotificationScheduler` glues the two
to stored preferences. Refreshes are serialized, and run on launch, on any settings change, and
whenever the location or calculation method changes. Never call `zonedSchedule` from a page.

Some reminders ask again until something is done: "how did you pray Fajr?" after each prayer
(then every two hours, never past midnight) until it is in the prayer log; Al-Kahf through Friday
until it has been read (75% of its pages in the reading log, or the "I've read it" button); and
salawat through Friday until the counter reaches `FridayProgress.salawatGoal`. Their ids are
numbered by date (`NotificationPlanner.prayerLogIds`, `kahfIds`, `fridaySalawatIds`), so
`FollowUpReminders` cancels the rest of a series — sent and pending — the moment it is done,
without rebuilding the week (after `NotificationScheduler.whenIdle()`, so a pass planned before
the event cannot queue it again). The planner skips a series that is already done when it queues.
Prayer-log asks cover only the first three days of the horizon: the plugin rewrites its whole
stored schedule for every alarm, so a pass costs the square of its length. `HomePage` calls
`NotificationScheduler.refreshIfStale()` on resume so an app kept alive in the background still
slides the window forward each day.

Notification taps and action buttons are resolved by `NotificationRouter` through
`appNavigatorKey`, using payloads like `quran:verse:2:255:play` or `log:fajr:2026-09-11:mosque`.
A payload that arrives before `HomePage` is up waits for `NotificationRouter.markReady()` —
anything pushed over the splash is replaced along with it. Adhan sounds are declared in
`NotificationService.adhanSounds` and shipped in `android/app/src/main/res/raw/` (see
`android/adhan_sounds.md` before adding one). Users can also import any audio file: `MainActivity` copies it into the
MediaStore notifications collection and returns a `content://` URI, because Android only plays a
sound the system itself can read. Android freezes a channel's sound at creation, so every sound —
bundled or imported — gets its own channel via `adhanChannelFor`.

Every sound the user imports, picks or downloads is kept in `SavedAdhanStore` (preferences key
`saved_adhans_v1`, not backed up: the URIs exist on one phone only) and listed by
`AdhanSoundPicker`. Deleting one moves the prayers using it to a bundled adhan, reschedules, then
removes its channel and the file (`deleteSound` refuses anything the app does not own). A restored
backup drops custom sounds the phone does not have.

On Android 8+ an adhan is not left to the channel's sound, which a volume key cuts off:
`alarms/AdhanPlaybackService` (foreground, `mediaPlayback`) plays the channel's sound as an alarm
under a media session, so the volume keys change its level. It ends by itself, from Stop, by
dismissing or tapping the alert, or by turning the phone face down (`FlipDetector`, the
`flipToStopAdhan` preference). The alert then sits on the silent `adhan_playing_*` channels.
`AdhanPlayback.play` returns false whenever it cannot do this — no background start allowed,
channel off, Do Not Disturb, a call, an unreadable sound — and the alert is posted on the sound's
own channel as before. Keep that fallback: an adhan must never be lost.

## Word meanings and offline tafsirs (QuranEnc.com)

- **Terms** (IslamHouse / QuranEnc): never change the text, show the source and its **version**
  beside it, follow new versions, no unsuitable ads. The app only takes off a verse number the file
  repeats in front of the text; everything else is shown as published.
- **Word meanings:** `assets/data/word_meanings.json` («السراج في بيان غريب القرآن»), written by
  `python3 tool/sync_word_meanings.py`. Each entry is `[start, count, word, meaning]`, placed in the
  `quran` package's Hafs text by `split(' ')`; `start` is -1 where it could not be placed (listed, not
  marked). Re-run it after upgrading `quran`: `test/word_meanings_test.dart` fails when a mark no
  longer sits on its word. Hafs only.
- **Marks:** `WordMarks.apply` underlines words in the runs the verse already has (plain or tajweed)
  and splits them only at word edges. The mark is a dotted line, never a letter colour: tajweed owns
  those.
- **Downloads:** `QuranEncLibrary` fetches a work's CSV (falling back to the documented per-surah
  API), refuses anything short of 6236 verses, and only then replaces the older copy (Hive:
  `quranenc_texts`, `quranenc_meta`). `tafsirLibraryProvider` drives the sheet and checks for new
  versions weekly. The Arabic works are missing from the site's `translations/list`; their keys are
  in `QuranEncWork`.
- **Preview:** `site_preview.dart` takes `p=tafsir|tafsir_library|meanings&s=18&v=45`.

## Hadith of the day and hadith library (HadeethEnc.com)

`lib/features/hadith/`, fully offline. Data in `assets/data/hadith/` is **generated** by
`python3 tool/sync_hadith.py [ar.sqlite en.sqlite]` (no arguments downloads them): an
index plus 200-hadith text chunks. Never edit those files or a hadith's text.

* Terms of the source: text verbatim; «HadeethEnc.com», grade and attribution beside every
  hadith; version kept; free access. The picture card therefore has no source-line switch.
* Only sahih / hasan and their qualified forms ship; weak, mixed, partial ("صحيح دون …")
  and unruled ones are excluded and listed by the script.
* The daily card picks from `tool/data/daily_hadith_ids.json`, a **hand-reviewed** list
  (general ≤ 220 characters; Ramadan, last ten, Dhul-Hijjah and Friday pools). After a data
  update the script fails if an id is gone, too long or (general) no longer plainly sahih.
  Read every hadith before adding it: nothing that needs context to stand alone.

## Keep Flutter and packages current

Agents MUST use the latest stable Flutter SDK and the newest compatible package versions.

- Before adding a package, check pub.dev for the current stable version. Do not copy old versions from memory.
- After Flutter upgrades: `flutter pub upgrade --major-versions`, then `flutter analyze` and `flutter test`.
- Prefer Material 3 widgets: `NavigationBar`, `NavigationDestination` (with `selectedIcon`), `FilledButton` / `FilledButton.tonal`, `SegmentedButton`, `MenuAnchor`, `SearchAnchor`, `ListTile`, `Switch.adaptive`, `Card`, `CircleAvatar`, `CircularProgressIndicator.adaptive`.
- Use `Color.withValues(alpha:)` instead of `withOpacity`.
- HTTP only through `SecureHttpClient` (`lib/core/services/secure_http_client.dart`). Never construct a raw `Dio()` for production APIs.
- Never fetch Quran text or prayer times over the network — both are available on device.
- Every `AudioSource` needs a `MediaItem` tag: `just_audio_background` is initialized globally and throws without one.
- Log with `AppLogger`, never `print`.
- Validate coordinates, surah/juz numbers, search queries, and reciter URLs before network I/O.
- Android: keep `usesCleartextTraffic=false` and `network_security_config.xml`. Do not allow HTTP.
- UI copy stays bilingual via `context.tr`. Touch targets >= 48px. Respect `MediaQuery.disableAnimationsOf`.

## Architecture rules for agents

- Domain layer: no Flutter, Dio, Hive, or Riverpod imports.
- Failures: return `Either<Failure, T>` across data/domain. Map exceptions in the repository impl.
- State: Riverpod. Use `ConsumerWidget` / `ConsumerStatefulWidget`. `ref.watch` in `build`, `ref.read` for one-off actions.
- UI strings: `context.tr('key')` in `app_localizations.dart`. Add both `ar` and `en`.
- Theme: `AppTheme` + `design_colors.dart`. Do not hardcode random colors.
- Keep widgets small. Put API/cache work in services or data sources, not in pages.
- `app_router.dart` is a stub. Do not assume go_router is the live navigator until it is wired in `main.dart`.

## Secrets and API keys

**Never put a key in the repository.** Keys reach the build through
`--dart-define` from a GitHub Actions secret, and every one of them is absent
by default so the app still builds and works without it.

### `MAPS_EMBED_KEY` — the map on the nearest-mosques screen

Optional. Without it the screen still works: the OpenStreetMap list, and the
button that hands the search to whichever maps app is installed. With it, an
embedded Google map is drawn above the list showing mosques OpenStreetMap has
not been given — which in most Egyptian cities is nearly all of them.

To set it up:

1. Google Cloud Console → APIs & Services → Credentials → create an API key.
2. **Restrict it to the Maps Embed API and nothing else.** This is not
   optional and it is the whole security model. A key in a published APK can
   be extracted by anyone; the Maps Embed API is free with no request cap, so
   a key that unlocks only it is worth nothing to whoever extracts it. Leave
   it unrestricted, or restricted to anything billable, and it is a blank
   cheque — Places Nearby Search alone bills $32 per thousand calls past five
   thousand a month.
3. Add it as repository secret `MAPS_EMBED_KEY`.

Locally: `flutter run --dart-define=MAPS_EMBED_KEY=…`.

Do **not** use a key found in a tutorial or a gist. It belongs to someone
else, cannot be restricted by you, and stops working for every user the moment
its owner revokes it.

## GitHub APK workflow

Workflow: `.github/workflows/android-apk.yml`

Release APK is **debug-signed** (see `android/app/build.gradle.kts`) so testers can install it. Not for Play Store.

| Command / trigger | Builds APK | Replaces rolling `apk-latest` (deletes previous) | Creates kept versioned release |
|---|---|---|---|
| `git push origin master` | yes | yes | no |
| commit message contains `[release]` then push | yes | yes | yes (from pubspec version) |
| `./scripts/release.sh 1.1.0+2` | yes | yes | yes (`v1.1.0`) |
| `git tag v1.1.0 && git push origin v1.1.0` | yes | yes | yes |
| Actions → Run workflow | yes | checkbox `update_latest` | checkbox `create_versioned_release` |
| commit message contains `[skip apk]` | no | no | no |

Rolling release URL: https://github.com/if12is/islamic-app/releases/tag/apk-latest  
Actions: https://github.com/if12is/islamic-app/actions

Manual dispatch via GitHub CLI:

```bash
# Build + replace rolling APK only
gh workflow run android-apk.yml -f update_latest=true -f create_versioned_release=false

# Build only, do not touch GitHub Releases
gh workflow run android-apk.yml -f update_latest=false -f create_versioned_release=false

# Build + versioned release (kept) + replace latest
gh workflow run android-apk.yml -f update_latest=true -f create_versioned_release=true -f version=1.1.0+2
```

Never delete versioned tags (`v1.x.x`) unless the user asks. Only `apk-latest` is deleted/recreated.

### What's new (shown in the in-app update dialog)

`whats_new.json` at the repo root holds the change list the update dialog shows, in the app's
language: `{"ar": [...], "en": [...]}`, at most 8 short lines each, written for the person
holding the phone — no version codes, commit hashes, backticks, or English inside the Arabic
list. CI compacts it into an HTML comment in the release body (`<!-- whats-new {...} -->`),
invisible on GitHub; `UpdateService.parseWhatsNew` reads it back. **Update it whenever you push
something a user would notice** — the rolling release reuses whatever the file says at that
commit. `test/whats_new_test.dart` checks the shape.

The default `GITHUB_TOKEN` cannot write repository secrets. The **Signing key** workflow needs `SIGNING_KEY_ADMIN_TOKEN` (PAT with Secrets: Read and write), or run `./scripts/mint-signing-key.sh` locally.

## Google Play edition

Same code, second build: `.github/workflows/play-store.yml` builds an `.aab` on every push to
`master` and uploads it to Play when the `PLAY_SERVICE_ACCOUNT_JSON` secret exists (track from
the `PLAY_TRACK` variable, default `internal`). The Play edition is built with
`FAJR_STORE=play` (Gradle merges `android/app/src/playStore/AndroidManifest.xml`, which removes
`REQUEST_INSTALL_PACKAGES`, `USE_EXACT_ALARM`, `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` and the
OTA provider) and `--dart-define=STORE=play` (`AppDistribution.isPlayStore`: updates through
`PlayUpdateService` / Play In-App Updates, never GitHub). Never add a GitHub self-update path or
a restricted permission to the Play edition. Console steps and policy answers:
`store/GOOGLE_PLAY.md`. Privacy policy: `docs/privacy.html` — keep it true when features change.

## Do not

- Do not change `origin` to another GitHub user.
- Do not commit execute-bit-only chmod noise (`100644` → `100755`).
- Do not add Play Store signing keys to git.
- Do not implement exploits, malware, or scrape private data.
