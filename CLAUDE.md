# Islamic App — Claude Code

Follow **AGENTS.md** as the source of truth for architecture, local run, GitHub APK CI, and release commands.

## Repo

- GitHub: https://github.com/if12is/islamic-app
- Account: **if12is** (never if13is)
- App: Flutter Islamic client (prayer times, Quran, Azkar, Qibla, settings)
- Language for code, commits, and agent docs: English

## Run locally

```bash
cd islamic-app
flutter pub get
flutter devices
flutter run
```

Hot reload: `r`. Hot restart: `R`. Analyze: `flutter analyze`. Tests: `flutter test`.

## APK on GitHub

- Push `master` → build APK and **replace** rolling release `apk-latest` (previous APK is deleted).
- Versioned release (kept): `./scripts/release.sh 1.1.0+2` or tag `v1.1.0` or commit `[release]`.
- Skip APK build: commit message `[skip apk]`.
- Before pushing user-visible changes, update `whats_new.json` (short `ar` + `en` lines, no jargon) — it is the change list the in-app update dialog shows.
- Manual: `gh workflow run android-apk.yml` with `update_latest` / `create_versioned_release`.

Workflow file: `.github/workflows/android-apk.yml`

## Keep current

Always target the latest stable Flutter SDK and newest compatible packages (`flutter pub upgrade --major-versions`). Prefer Material 3 widgets. HTTP only via `SecureHttpClient`. Log with `AppLogger`. Do not invent old package versions from memory.

## Code rules

- Feature-first Clean Architecture: `domain` (pure Dart) → `data` → `presentation`.
- Riverpod for state. `Either<Failure, T>` at data/domain boundaries.
- Prefer Material 3 widgets (`FilledButton`, `NavigationBar`, `MenuAnchor`, `SegmentedButton`).
- Strings via `context.tr`. Theme via `AppTheme` / `design_colors.dart`.
- HTTP only via `SecureHttpClient`. Log with `AppLogger`.
- `HomePage` is the live navigator (IndexedStack under a glass tab bar). `app_router.dart` is a stub until wired.
- UI is Liquid Glass: use the shared `App*` widgets (`AppGlassButton`, `AppSheet`, `AppDialog`, `AppToast`, …) from
  `lib/core/widgets/`, not raw Material buttons/dialogs/sheets or the package directly. Read `docs/GLASS_DESIGN.md`.
- Extra UI strings go in `lib/core/localization/extra/strings_*.dart`, not the base dictionary.
- Do not commit `build/`, secrets, or file-mode-only changes.
