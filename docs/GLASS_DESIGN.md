# Liquid Glass — design guide for page authors

The app is dressed in **Liquid Glass** (the iOS 26/27 material) through the
[`liquid_glass_widgets`](https://pub.dev/packages/liquid_glass_widgets) package.
The shell, the theme and a set of shared widgets are done; you build *pages* on
top of them. This file is the contract. Read it before touching a screen.

> Package skill (API dictionary, golden rules): `.claude/skills/liquid-glass-widgets/SKILL.md`.
> Live catalogue of everything below: **Settings → معرض المكوّنات** (`DesignGalleryPage`,
> bottom of the page), where the glass settings can be changed live.

---

## 1. The idea in five lines

1. **Glass is the floating chrome, not the content.** Bars, buttons, sheets,
   dialogs, menus and the odd hero surface are refractive glass. Cards and rows
   in a scrolling list are **flat**.
2. **The background is alive.** `MeshBackground` paints four slow colour pools
   (green, gold) so the glass has something to bend. A flat colour behind glass
   is a grey rectangle.
3. **Green is the identity, gold is the accent** (unchanged). One gold thing per
   screen. Every colour comes from `context.tokens`.
4. **Use the shared widgets, not the package.** `AppGlassButton`, `AppSheet`,
   `AppDialog`, … wrap the package with this app's tokens, fonts, RTL handling
   and the user's glass settings. You should not need
   `package:liquid_glass_widgets` in a page; if you import it, `hide GlassContainer`
   (the app has its own class of that name).
5. **Never nest refractive glass in glass.**

---

## 2. How it is wired (so you know what you are standing on)

| Piece | Where |
|---|---|
| `LiquidGlassWidgets.initialize()` | `main.dart` `_bootstrap` |
| `LiquidGlassWidgets.wrap(theme, brightnessResolver: Theme.maybeBrightnessOf)` | `AppGlassScope`, mounted in `MaterialApp.builder` (also supplies the transparent `Material` the package needs) |
| Package theme from tokens + settings | `AppGlassTheme.build` (`core/theme/app_glass_theme.dart`) — cream glass in light, smoked-emerald in dark, brand-green glow; season-dressed because it reads the dressed tokens |
| Page transition | `GlassPageTransitionsBuilder` on every platform (`AppTheme.pageTransitionsTheme`) |
| User glass settings | `glassSettingsProvider` (`shared/providers/glass_settings_provider.dart`), model in `core/theme/glass_settings.dart` |
| The shell | `HomePage` = `GlassScaffold` + `IndexedStack` + `ShellTabBar` (+ `MiniPlayer` accessory) |
| Opening animation | `SplashScreen` hosts the shell; `SplashCover` / `SplashTimeline` reveal it |

### Glass settings (the "glass mode")

`GlassSettings { quality, style, intensity, reduceTransparency }`, persisted under
`glass_*` SharedPreferences keys (also carried by `BackupService`).

* **quality** — `auto` (default: the full lens shader on an Impeller phone, the
  light single-pass shader on the web / Skia — the package falls back by itself),
  `premium`, `standard`, `solid` (opaque, zero shaders, for weak phones).
* **style** — `ios27` (default) or `ios26` optics.
* **intensity** — 0.6 … 1.4, scales frost, blur, tint and lens thickness.
* **reduceTransparency** — frosted opaque panels, layered on any quality.

`AppGlass.of(context).isSolid` is true for `solid` *or* reduce-transparency.
Shared widgets already honour it; custom code that draws a surface should too.

Embed the settings UI anywhere with `const GlassStyleSettingsSection()` — no
arguments, carries its own spacing, includes a live preview.

---

## 3. Visual language

**When glass, when solid**

| Glass (refractive) | Flat / solid |
|---|---|
| App bar buttons, tab bar, mini-player, search/mic buttons | `AppCard`, `AppListRow`, shortcut tiles, settings rows |
| Sheets, dialogs, menus, toasts | Anything inside a long `ListView` |
| A hero surface (≤ 1–2 per screen) via `GlassContainer`; one that scrolls with the page passes `inContent: true` | Anything that holds paragraphs of text |
| Switch / slider / segmented lens (glass only while pressed) | Inputs and buttons *inside* a card or sheet (they flatten automatically) |

**Radii** `AppRadii`: cards `lg` (28), pills `pill`, icon tiles `sm`. Sheets use the
package's 38. Nothing in between — do not invent 12 or 18.
**Spacing** `AppSpacing` (4/8/12/16/24/32); page gutter `AppSpacing.page` (20) or
`AppDensity.of(context).pagePadding`. Separate with space and shadow, not rules.
**Typography** `AppTextStyles`: ReemKufi (`display`) titles, Cairo (`body`/`caption`)
text, AmiriQuran (`quran`) revelation. Never `google_fonts`.
**Colour** `context.tokens` only (`design_system_test.dart` fails on a
`Color(0x…)` literal outside the token file). Gold fills / ornaments are
`tokens.gold`; gold *text* is `tokens.goldInk`; text on gold is `tokens.onGold`.
Derive tints with `.withValues(alpha:)`.
**Legibility on glass** body text is `tokens.ink` / `inkMuted` on a card, never on
bare glass. Text that sits directly on glass (sheet, mini-player) uses
`AppGlass.denseSettingsOf(context)` — a harder tint than a control needs.

**Motion**
* Use `AppMotion` (160/260/460 ms, `enter`/`exit` curves). Springs come from the
  package (jelly indicator, liquid morph) — do not re-time them.
* Everything ambient stops under `MediaQuery.disableAnimationsOf` (the backdrop,
  the splash reveal, the package's springs). Perpetual animations must also stand
  down under `flutter test` (`isRunningFlutterTest`) or `pumpAndSettle` hangs.
* One motion per interaction. No bouncing cards, no parallax in lists.

**RTL** (Arabic is primary)
* Use `AlignmentDirectional`, `EdgeInsetsDirectional`, `PositionedDirectional`.
* Back arrow: `AppBackButton` points the right way; icons that mean a *direction*
  must flip, icons that mean a *thing* (forward-30, play) must not.
* Package RTL gotchas already handled for you: `GlassTabBar.minimizable` /
  `.searchable` pin their trailing button to the physical right, so in RTL the
  shell lays the bar out left-to-right, mirrors it with `Transform.flip` and flips
  every piece of content back (see `ShellTabBar`) — search ends up on the
  trailing (left) side and the condensed bar keeps the package's real spring
  morph; the scrollable
  `GlassSegmentedControl` keeps its lens in physical coordinates (`PillSelector`
  mirrors it). If you use a package widget not wrapped here, **test it in Arabic**.

---

## 4. Shared widgets (all in `lib/core/widgets/`)

### Page structure

```dart
AppScaffold(
  title: 'bookmarks',          // localization key — or titleWidget:
  showBack: true,              // glass back button
  actions: [AppIconButton(icon: Icons.add_rounded, tooltip: context.tr('done'), onPressed: _add)],
  body: ListView(padding: AppScaffold.scrollPaddingOf(context), children: [ … ]),
)
```
* `AppScaffold` — glass header (`AppGlassBar`), the right text direction, bottom
  clearance for the floating bar, and a living backdrop. **Inside a home tab it
  stays transparent over the shell's backdrop; pushed over the shell it paints its
  own** (`AppShellScope`). Always pad scrollables with `AppScaffold.scrollPaddingOf(context)`
  (it also clears the mini-player while it is up).
* `scrollUnderBar: true` — content scrolls *under* the header, which frosts in
  (iOS 27). Read `scrollPaddingOf` from a context **inside** the body (use a
  `Builder`), because the bar height is published to the body, not to the page's
  own `build`. The home dashboard does this.
* Large title: `final c = GlassLargeTitleController();` → `AppScaffold(largeTitleController: c)`
  and `CustomScrollView(controller: c.scrollController, slivers: [AppLargeTitle(text: …, controller: c), …])`.
* `MeshBackground(child:)` — the backdrop, if you build a custom screen. `animated:` forces
  it on/off.
* `AppShellScope` — set by the shell; read `AppShellScope.maybeOf(context)`.

### Surfaces

* `AppCard(child:, onTap:, raised:, accent:, corners:)` — flat translucent card; the default surface.
* `HeroCard`, `ProgressCard`, `AppListRow`, `SectionHeader`, `HintPill`, `GhostIconButton` — unchanged APIs, now on the glass palette.
* `GlassContainer(child:, borderRadius:, padding:)` — a real glass panel (old class name kept).
  Floating things only; `blur`/`showBorder`/`shadow` are ignored now.
* `AppSettingsSection(header:, footer:, children:)` + `AppListTile` + `AppSwitchTile` — the grouped settings look.

### Controls

```dart
AppGlassButton(label: context.tr('retry'), icon: Icons.refresh_rounded,
    style: AppButtonStyle.primary, onPressed: _reload)        // primary | accent | glass | quiet
AppIconButton(icon: Icons.share_rounded, tooltip: …, onPressed: …, flat: false, badge: '3')
PillSelector<int>(value: v, onChanged: …, options: [PillOption(value: 0, label: '…')])  // = AppSegmentedControl
AppChip(label: 'Meccan', selected: s, onChanged: …)
AppSwitch(value:, onChanged:)         AppSwitchTile(title:, subtitle:, value:, onChanged:)
AppSlider(value:, min:, max:, onChanged:)
AppProgress.circular() / AppProgress.linear(value: .4)
GlassSearchField(controller:, hintText:, onVoiceSearch:)      AppTextField(controller:, hintText:)
```

### Overlays

```dart
final v = await AppSheet.show<String>(context: context, title: '…',
    size: AppSheetSize.fitted /* or expandable */, builder: (sheet) => … Navigator.pop(sheet, 'x'));
final ok = await AppDialog.confirm(context: context, title: '…', destructive: true);
await AppDialog.show<T>(context: context, title: '…', actions: [AppDialogAction(label: '…', value: …)]);
AppToast.show(context, context.tr('copied'), type: AppToastType.success);   // replaces SnackBar
AppMenuButton(items: [AppMenuItem(label: '…', icon: Icons.copy, onTap: …)])  // replaces PopupMenuButton
```
Sheets publish a *solid* surface to their content so buttons/switches/fields inside
render flat. Pass `solid: true` for a sheet that is opaque at every detent.

### Raw Material → replacement

| Raw | Use |
|---|---|
| `FilledButton`/`ElevatedButton`/`OutlinedButton`/`TextButton` | `AppGlassButton` |
| `IconButton` (in a bar / floating) | `AppIconButton` (`flat: true` in a row) |
| `SwitchListTile` / `Switch` | `AppSwitchTile` / `AppSwitch` |
| `Slider` | `AppSlider` |
| `AlertDialog` / `showDialog` | `AppDialog` |
| `showModalBottomSheet` | `AppSheet.show` |
| `SnackBar` | `AppToast.show` (a legacy SnackBar is lifted above the bar in tabs, but still looks Material) |
| `PopupMenuButton` | `AppMenuButton` |
| `SegmentedButton` / `ChoiceChip` / `FilterChip` | `PillSelector` / `AppChip` |
| `ListTile` | `AppListTile` |
| `TextField` in a form | `AppTextField` (search: `GlassSearchField`) |
| `CircularProgressIndicator` / `LinearProgressIndicator` | `AppProgress` |

### The shell (read-only for pages)

* `ShellTabBar` / `ShellDestination` — the floating capsule: icon + label tabs, a lifted
  lens pill for the selected one, a round search button at the trailing end. It is
  `GlassTabBar.minimizable`: **scrolling a tab page down condenses the bar into the
  selected tab's circle and the mini-player shrinks beside it into a compact
  icon + title + play chip; scrolling up, reaching the top, switching tab (tap, deep
  link or notification) or a track starting springs it all back.** `HomePage` feeds
  one `GlassTabBarMinimizeController` from a `NotificationListener` around the
  `IndexedStack` (vertical, depth 0 only — carousels, nested scrollables and pushed
  pages such as the reader never reach it). Pages do nothing to take part. In the condensed
  circle the tab shows its icon alone (a 50 px circle has no room for a legible label). Under
  reduce-motion the package's springs snap instead of animating.
* `MiniPlayer` → `MiniPlayerCapsule` (+ `NowPlayingStrip`, the old name, kept for the Broadcasts
  page) — one anatomy in two shapes, in the reading direction: **artwork tile · title
  (+ subtitle when there is width) · play/pause · skip**.
  *Expanded* (above the bar, 60 high): 44 tile with 8 padding all round, title + subtitle, a
  slim determinate **progress bar** under them, play/pause, skip (+30 s; next verse for verse
  audio). *Condensed* (beside the condensed tab circle): 50 high — the same height, centre line
  and full roundness as that circle and the search button — a 36 tile, the title (and the
  subtitle from ≈116 px of text width), and play/pause with the progress as a **ring** around
  it; no skip. Live radio has no duration: a steady live dot + rule (expanded) or a faint ring
  (condensed) replaces the progress; while a duration is unknown the bar keeps its place and
  fades out. Tap targets are ≥ 44 px; tap opens the full player; swipe down or long-press the
  tile stops it. `playbackProgressProvider` supplies the position (override it in tests / the
  harness), `playbackFraction` is the pure position/duration helper, `nowPlayingActiveProvider`
  says whether it is up.
* `ShellSearchSheet` — what the search button opens (offline Quran/verse search +
  "Which verse is this?").
* Tab pages needing extra bottom room: `AppShellScope.maybeOf(context)?.extraBottomInset`.

### Localization

Add strings to `lib/core/localization/extra/strings_<area>.dart`
(`kEn…`/`kAr…`), **both languages, keys unique** — never to the 2,900-line base file.
They are merged once at start-up; a duplicate key asserts in debug.

---

## 5. Do / Don't

**Do**
* Use the shared widgets and `context.tokens`; add both `ar` and `en` strings.
* Keep long lists flat: `AppCard` / `AppListRow`. One glass hero per screen at most.
* Put floating actions (`AppGlassButton`, `AppIconButton`) on the *page*, outside cards.
* Honour reduce-motion and `AppGlass.of(context).isSolid` in anything custom.
* Test in Arabic **and** English, light **and** dark, at 320 px and 1.3× text.

**Don't**
* Don't nest refractive glass in glass: no `AppGlassButton`/`AppIconButton` (non-`flat`)
  inside a `GlassContainer`, a glass sheet body or the mini-player.
* Don't wrap a page body in `BackdropFilter` / hand-roll frosted boxes.
* Don't put glass behind long text, or text directly on bare glass without
  `AppGlass.denseSettingsOf`.
* Don't use a colour literal, a second accent, or gold for text (use `goldInk`).
* Don't add a second `MeshBackground` to a tab page.
* Don't call `showModalBottomSheet`/`showDialog`/`SnackBar` in new code.
* Don't put perpetual animations in a page without a reduce-motion / test guard.

---

## 6. Performance rules

* **Glass layers per screen:** the chrome is already ~5 (header buttons, tab bar,
  search button, mini-player). Budget **at most two more** floating glass surfaces
  visible at once. Anything that scrolls is flat.
* Every real glass surface re-reads the backdrop on every scroll frame. A
  `GlassContainer` that scrolls with the page takes `inContent: true`: the same tint
  and rim painted flat, real glass only while a season's ornaments are behind it.
  The floating chrome (header buttons, tab bar, search) stays real glass.
* Inside `ListView`s use `AppCard`/`AppListRow` (zero shaders, zero backdrop reads).
  If you must put a package widget in a list, give it
  `surfaceStyle: GlassSurfaceStyle.solid`.
* Buttons/inputs inside an `AppCard` or `AppSheet` inherit solid automatically.
* `GlassSwitch`/`GlassSlider`/segmented controls mount their lens shader only while
  touched, so any number of them in a settings list is fine.
* Ambient motion (`MeshBackground`, the seasonal ornaments, the countdown arc) runs on
  the one `AmbientClock` (20×/s), never on its own `Ticker`: a ticker asks for a frame
  at every vsync, and every frame runs every backdrop blur again. The clock holds still
  during a scroll (`AmbientScrollGate`, mounted in `main.dart`) and whenever the app is
  not in front, the notification shade included. `AmbientClock.instance.addListener`
  only while `TickerMode` is on.
* `MeshBackground` draws its wash into a half-resolution image and stretches it, and
  stops under reduce-motion / solid mode / when covered by a route. Do not stack more
  animated full-screen layers on it.
* `IndexedStack` does not stop a hidden tab's animations; the shell wraps each tab in
  `TickerMode`. A per-second timer must rebuild only when what it shows changes.
* Leave `GlassScaffold(enableBackgroundSampling: false)`: sampling re-captures the wash
  with `toImage` while glass moves and paints it over the content behind the glass.
* On web / Skia the package uses its lighter shader automatically; design so both look right.
* The bar condensing is the package's own morph (one backdrop read, springs). The
  content clearance (`AppShellScope.extraBottomInset`, `navClearance`) deliberately
  does **not** change with it, so nothing under the bar jumps while scrolling; keep
  using `AppScaffold.scrollPaddingOf`.

---

## 7. Testing recipe

**Unit / widget**
```bash
export PATH=/tmp/claude-0/flutter/bin:$PATH CI=true
flutter analyze        # the many deprecated_member_use infos are pre-existing
flutter test           # must stay green
```
Mount like the app: `MaterialApp(builder: (c, child) => AppGlassScope(lightTokens: …, darkTokens: …, child: child!))`
inside a `ProviderScope` (see `test/glass_widgets_test.dart`). Layout safety:
`test/layout_overflow_test.dart` and the 320/390/768 · light/dark · RTL/LTR · 1.3×
matrix in `test/glass_widgets_test.dart`. Package finders: the tab bar draws each label
twice (lens copy) — use `findsWidgets`.

**Real browser (Playwright, Chromium)**
```bash
flutter build web --release --no-tree-shake-icons --no-web-resources-cdn   # flag REQUIRED (CanvasKit CDN is blocked)
(cd build/web && python3 -m http.server 8811 &)
NODE_PATH=$(npm root -g) node tool/web_check/glass_shot.cjs http://127.0.0.1:8811/ /tmp/claude-0/shots/<you> \
  '[{"wait":6000},{"shot":"home"},{"click":[285,793]},{"wait":1500},{"shot":"quran"}]' dark ar
```
`glass_shot.cjs` seeds theme + language (`light|dark`, `ar|en`) through localStorage,
supports `drag`, `scroll`, `type`, `burst` (use `drag` — a mouse wheel carries no scroll direction, so it will not condense the bar); `SEED='{"flutter.glass_quality":"\"solid\""}'` seeds
any preference (e.g. test solid mode). Tab centres on a 390×844 viewport, Arabic:
Home x≈343, Quran 285, Azkar 230, Wird 173, Prayer 118 (y≈793), search button x≈47
(English mirrors: Home 46 … search 343). **Look at every screenshot** — alignment,
contrast of text on glass in both themes, clipping, RTL.

**Mini-player without a network:** `tool/web_check/preview_main.dart` is the real app
with a faked "surah playing" state; build with `-t tool/web_check/preview_main.dart --output build/web_preview`
(`?gallery=1` opens the design gallery).

**Animations:** the splash reveal is a pure function of progress — render
`SplashCover(progress: AlwaysStoppedAnimation(t))` in a widget test (see
`test/splash_reveal_test.dart`) rather than screenshotting a 1.6 s animation in a
software-rendered browser.

---

## 8. Known limitations

* The premium lens shader (Impeller: iOS Metal / Android Vulkan/GLES) cannot run on
  the web; the look there is the package's `standard` tier. Premium is untested on a
  physical device in this repository's CI.
* In RTL the bar is mirrored with `Transform.flip` (the package cannot place its
  trailing button on the left). The premium shader samples the backdrop in local
  coordinates; a left-right flip of a symmetric capsule should be invisible but was
  only verified on the web's `standard` tier. If it ever shows, `solid` quality or
  `GlassTabBar.bottom` + `extraButton(placement: left)` (no condensing) is the fallback.
* `AppToast` floats at the top; a plain `SnackBar` still works but looks Material.
* Only the pages that already use `AppScaffold` get the glass header; the few that
  build a raw `Scaffold` (`settings_page`, `surah_reader_page`, `hifz_quiz_page`,
  `onboarding_page`) keep their own and must be migrated by their page author.
