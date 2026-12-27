<div align="center">

<img src="docs/assets/brand/icon-192.png" width="96" alt="Fajr Al-Muslim app icon">

# فجر المسلم · Fajr Al-Muslim

**يومك يبدأ من هنا** — prayer times computed on your device, an adhan that arrives on time,
the whole Mushaf, a recitation check that listens on the phone, azkar, and a daily wird, all in a
Liquid Glass interface. No ads, no account, and it works offline.

[**Website & downloads**](https://if12is.github.io/islamic-app/) ·
[Android APK](https://github.com/if12is/islamic-app/releases/download/apk-latest/Fajr-latest-arm64-v8a.apk) ·
[iPhone IPA](https://github.com/if12is/islamic-app/releases/download/apk-latest/Fajr.ipa) ·
[All releases](https://github.com/if12is/islamic-app/releases)

![Version](https://img.shields.io/badge/version-1.7.2-0F6B4F)
![Flutter](https://img.shields.io/badge/Flutter-stable-0A4A37)
![Platforms](https://img.shields.io/badge/platforms-Android%20%7C%20iOS-AF7B21)
![Languages](https://img.shields.io/badge/languages-العربية%20%7C%20English-12261F)

</div>

<p align="center">
  <img src="docs/assets/cards/home.webp" width="200" alt="Home">
  <img src="docs/assets/cards/glass.webp" width="200" alt="The floating glass tab bar and mini-player">
  <img src="docs/assets/cards/which_ayah.webp" width="200" alt="Recitation check">
  <img src="docs/assets/cards/reader_green.webp" width="200" alt="Green Mushaf page">
</p>

---

## Download

| Platform | File | Notes |
|---|---|---|
| **Android** (most phones) | [Fajr-latest-arm64-v8a.apk](https://github.com/if12is/islamic-app/releases/download/apk-latest/Fajr-latest-arm64-v8a.apk) | 64-bit. The right choice for almost any phone from the last eight years. |
| Android (older, 32-bit) | [Fajr-latest-armeabi-v7a.apk](https://github.com/if12is/islamic-app/releases/download/apk-latest/Fajr-latest-armeabi-v7a.apk) | Use this only if the first one will not install. |
| **iPhone** | [Fajr.ipa](https://github.com/if12is/islamic-app/releases/download/apk-latest/Fajr.ipa) | Unsigned. Install with Sideloadly, AltStore or TrollStore; not on the App Store yet. |

The links always point at the newest build. Android updates are offered from inside the app.
Installation steps for both platforms are on the [website](https://if12is.github.io/islamic-app/#download).

## Features

### Liquid Glass
- A floating glass tab bar with a lifted lens on the selected tab and a round search button; the glass mini-player sits above it while audio is loaded.
- Scrolling a tab down condenses the bar into the selected tab's circle with the mini-player beside it; scrolling up, reaching the top or switching tab restores both.
- Light (cream) and dark (smoked emerald) glass over a slow living background that stops under reduce-motion.
- **Settings → Liquid Glass**: quality (auto, premium, standard, solid), style, intensity and reduce-transparency, with a live preview.

### Prayer times
- Computed on the device by astronomical calculation (`adhan`), for any day ahead, with no connection.
- Eight calculation methods, Hanafi Asr, high-latitude rules, and per-prayer adjustment to the minute.
- Log each prayer as you prayed it: in the mosque, in congregation, alone, or made up.
- A glass hero with the day's arc, a countdown to the next prayer and a five-prayer timeline.
- A printable monthly timetable, a Ramadan imsakiya for your own city, a glass qibla compass with a spring needle, a nearby-mosques radar, and travel mode.
- A home-screen widget with the next prayer, a countdown, and the Hijri date.

### An adhan that arrives on time
- **Six weeks of alerts written to the device.** A native alarm engine holds the plan, so alerts keep coming even if the app is not opened for days.
- **A full day of alarm-clock alarms** armed at a time, the kind Android treats most strictly. One that fires re-arms the next day, so a dropped alarm does not end the chain.
- Re-armed by itself after a reboot, an app update, a clock or time-zone change, or travel.
- **Next prayer in the status bar** (opt-in): a live countdown that also keeps vendor battery managers from force-stopping the app.
- Adhan, notification, vibrate or silent per prayer, a separate Fajr adhan, pre-adhan and iqama alerts, quiet hours.
- **"Is the adhan actually arriving?"**: a delivery check that reports what arrived and what was missed, names the blocking setting, gives step-by-step fixes per phone brand (Honor, Huawei, Xiaomi, Samsung, Oppo, Vivo and more), and copies an alerts log to send.

### Adhan library
- 27 voices from the Haramain, Egypt, al-Aqsa, the Levant, the Gulf, the Maghreb, Turkey, Asia and Africa: old and rare recordings beside modern ones.
- Preview before choosing; each voice is downloaded only when picked.

### The Mushaf
- All 114 surahs in the Uthmani script, bundled with the app.
- Index by surah, juz, hizb or page; tajweed colouring across twelve rules.
- Page colours (light, sepia, dark, deep green, and the illuminated Green and Blue Mushaf pages) and Mushaf-style surah titles (arch, plaque, star banner, simple bar, plain) that follow the page colour or stay as you pin them.
- Tafsir on every verse, bookmarks with notes, sharing as an image, and export as video.
- Verse-by-verse recitation with synchronised highlighting, background playback, range repetition and a sleep timer.
- A khatmah plan that works out the daily portion, and spaced-repetition hifz with a finish-the-verse quiz.
- **Recitation check**: recite from memory and the hidden words of the passage appear as you say them, with slips marked live, an optional first-letter hint and a no-grades summary.
- **"Which ayah is this?"**: recite a verse and the app finds it.
- Both are done by the Tilawa engine **on the device**: your voice never leaves the phone. The first use downloads the listening model once (a Full and a Lighter one); after that it works offline.

### Azkar and the daily wird
- The complete Hisn al-Muslim: 136 chapters with their virtues and references.
- Morning and evening azkar anchored to the sun, not to a fixed hour.
- A misbaha dial that keeps its count (rounds of 33 or an open count), ruqyah, the 99 names, and salawat.
- A daily wird with pages, azkar and tasbih; add any surah, juz or chapter in one tap, with a streak and a year heat map.

### Haramain and broadcasts
- **This week's imams of the Haramain**: who leads each prayer in Makkah and Madinah, refreshed weekly from two sources.
- A shelf of rare recitations by the imams of the Haramain.
- Quran radio from Cairo and dozens of stations, plus the Quran and Sunnah channels live.

### And more
- A Hijri calendar with the white days, Mondays and Thursdays, and the Eids marked.
- A zakat calculator on the gold or silver nisab.
- **Seasons**: through Ramadan, the last ten nights, Eid al-Fitr and Eid al-Adha the app changes its own colours and ornaments (lanterns, stars, confetti), with a short intro film once a day that can be skipped or switched off.
- **Export and share**: any verse as an image; a video of a verse range in the reciter's voice, portrait, square or landscape; the Ramadan imsakiya as a poster for your own city; the monthly timetable as an image or text.
- Arabic (RTL) and English, a full dark theme, and backup to a file.

**Privacy:** no ads, no tracking, no account. What you save stays on the device. Crash reports, without your name or location, can be turned off in Settings.

## Gallery

<p align="center">
  <img src="docs/assets/cards/reader.webp" width="180" alt="Mushaf page">
  <img src="docs/assets/cards/quran_index.webp" width="180" alt="Quran index">
  <img src="docs/assets/cards/azkar.webp" width="180" alt="Azkar">
  <img src="docs/assets/cards/azkar_cards.webp" width="180" alt="Add to your wird">
</p>
<p align="center">
  <img src="docs/assets/cards/wird.webp" width="180" alt="Daily wird">
  <img src="docs/assets/cards/prayer_log.webp" width="180" alt="Prayer log">
  <img src="docs/assets/cards/prayer_tools.webp" width="180" alt="Prayer tools">
  <img src="docs/assets/cards/hijri_calendar.webp" width="180" alt="Hijri calendar">
</p>
<p align="center">
  <img src="docs/assets/cards/broadcasts.webp" width="180" alt="Broadcasts and radio">
  <img src="docs/assets/cards/rare_recitations.webp" width="180" alt="Rare recitations">
  <img src="docs/assets/cards/haramain_imams.webp" width="180" alt="This week's imams of the Haramain">
  <img src="docs/assets/cards/home_dark.webp" width="180" alt="Dark theme">
</p>

The full gallery, with every screen, is on the [website](https://if12is.github.io/islamic-app/#gallery).
All images are real captures of the app's web build, regenerated by one command (see
[Website](#website) below; the older store-card pipeline is in [`ads/README.md`](ads/README.md)).

## Architecture

Feature-first Clean Architecture with Riverpod:

```
lib/
├── core/            # services, theme, localization, shared widgets
│   └── services/    # prayer calculation, notification planner, alarm bridge, secure HTTP
├── features/
│   ├── home/         prayer_times/   quran/      azkar/
│   ├── broadcasts/   haramain/       settings/   onboarding/
│   └── <feature>/{domain,data,presentation}
└── shared/          # app-wide providers and widgets

android/app/src/main/kotlin/.../alarms/
├── AlarmEngine.kt        # arms a day of alarm-clock alarms, records delivery
├── PrayerPlan.kt         # the six-week plan on disk, history and event log
├── PrayerAlarmReceiver.kt# shows each alert, re-arms; reboot/update/clock recovery
├── NextPrayerService.kt  # the opt-in status-bar countdown (foreground service)
└── AlarmChannel.kt       # the method channel Dart talks to
```

- Domain is pure Dart; data sources return `Either<Failure, T>`.
- All HTTP goes through `SecureHttpClient` (host allowlist); logging through `AppLogger`; strings through `context.tr`.
- Prayer times and the Mushaf are local, so the core of the app never needs the network.

More detail: [ARCHITECTURE.md](ARCHITECTURE.md) · [DEVELOPMENT.md](DEVELOPMENT.md) · [AGENTS.md](AGENTS.md).

## Tech stack

Flutter (latest stable) · Riverpod · Material 3 · `adhan` · `hijri` · `quran` · Dio · Hive · SharedPreferences ·
just_audio (+ background) · flutter_local_notifications with a native Kotlin alarm engine · home_widget ·
geolocator · flutter_compass · webview_flutter (on-device Tilawa recitation engine) · ffmpeg_kit (verse video export) · ota_update.

Fonts: Cairo (interface), Reem Kufi (display), Amiri Quran and Scheherazade New (Quran text).

## Build and run

```bash
git clone https://github.com/if12is/islamic-app.git
cd islamic-app
flutter pub get
flutter run
```

```bash
flutter analyze   # static analysis
flutter test      # the full suite (970+ tests)
```

### Releases (GitHub Actions)

Every push to `master` builds the Android APKs and the iOS IPA and **replaces** the rolling
[`apk-latest`](https://github.com/if12is/islamic-app/releases/tag/apk-latest) release.

| Trigger | `apk-latest` | Versioned release |
|---|---|---|
| `git push origin master` | replaced | no |
| commit message contains `[release]` | replaced | yes |
| `./scripts/release.sh 1.6.5+41` or tag `v1.6.5` | replaced | yes |
| commit message contains `[skip apk]` | skipped | skipped |

Before a user-visible push, update [`whats_new.json`](whats_new.json): the short Arabic and English lines the in-app update dialog shows.
Workflow: [`.github/workflows/android-apk.yml`](.github/workflows/android-apk.yml).

### Website

The site lives in [`docs/`](docs/) and is served by GitHub Pages at
**https://if12is.github.io/islamic-app/**. It reads the latest version and file sizes from the
GitHub Releases API, so it never needs editing for a new build.

Its screenshots (`docs/assets/{screens,long,cards}`) are generated from a fresh web build of the app
with fake but plausible data, by [`tool/web_check/site_shots.cjs`](tool/web_check/site_shots.cjs):

```bash
export NODE_PATH=$(npm root -g)          # Playwright with Chromium; Python 3 + Pillow for WebP
node tool/web_check/site_shots.cjs --build   # ~1 min build + ~10 min of shots; --only=home,quran for a few
```

The harness it drives (`tool/web_check/site_preview.dart`) is the real app plus seeded data and fakes for
what a headless browser cannot give it (audio, the recitation engine, the network). It is not part of the app.

## Contact

- 📧 Email: [ahmed.elsayed.dev1@gmail.com](mailto:ahmed.elsayed.dev1@gmail.com)
- 🐛 Issues: [GitHub Issues](https://github.com/if12is/islamic-app/issues)
- 🌐 Website: [if12is.github.io/islamic-app](https://if12is.github.io/islamic-app/)

If the adhan does not arrive on your phone, open **Settings → Notification centre → "Copy the alerts log"** and attach it to your message.

---

<div align="center"><b>Made with care for the Muslim community</b> · Version 1.7.2</div>
