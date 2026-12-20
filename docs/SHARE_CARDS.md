# Share cards — one engine, four surfaces

Every picture the app sends out (a verse, a dhikr or du'a, the imsakiya, and the
frame of an ayah video) is drawn by the same engine in `lib/core/share/`. A
surface supplies *what is on the card*; the engine supplies *how it looks*.

| Surface | Content widget | Page |
|---|---|---|
| Verse (1–10 verses) | `AyahShareCard` | `AyahSharePage` (opened from the verse sheet) |
| Dhikr / du'a / list | `AzkarShareCard(set: AzkarShareSet)` | `AzkarSharePage(set:)` |
| Imsakiya (month / ten days / today) | `ImsakiyaPoster`, `ImsakiyaSlide`, `ImsakiyaTodayCard` | `ImsakiyaSharePage` |
| Ayah video + still | `AyahVideoFrame` | `AyahVideoStudioPage` |

## The pieces

* `ShareBackground` — a photo (`photo:P01`), a plain colour (`simple:S06`) or a
  pattern (`pattern:khatim:emerald`), stored as that short string.
* `ShareStyle` — everything the user can change: background, layout
  (centred / bottom / framed / minimal), shape (9:16, 4:5, 1:1, 16:9 for video),
  font, size, scrim strength, text colour, photo blur / position / zoom, and the
  toggles (translation, source line, ornament, count badge, app mark, Western
  digits, plus per-surface `extras`). `ShareStyleStore` keeps the last one of
  each `ShareSurface` in SharedPreferences (`share_style_v1_<surface>`);
  `shareStyleProvider(surface)` is the Riverpod handle.
* `ShareCard` / `ShareCard.composed` (`share_shell.dart`) — draws the ground,
  the scrim and the content at export size. Lay it out at the export size and let
  a `FittedBox` shrink it for the screen: the preview is then exactly the file.
  `ShareLayer` splits a card into background and content, which the video uses.
* `ShareStudio` — the page: preview, background picker, options sheet, Share and
  Save. Surfaces only hand it cards.
* `ShareBackgroundSheet` / `ShareOptionsSheet` — the shared panels.

## Legibility is measured, not hoped for

Each photograph carries, per region (`centre` for the centred / framed / minimal
layouts, `bottom` for the bottom layout), the black scrim that keeps light type
at 4.5:1 and the white veil that keeps dark type at 4.5:1 against the region's
90th / 10th-percentile luminance, and the cheaper ink. `ShareStyle.resolvedInk`
and `scrimAlpha` read them; "scrim strength" in the options scales them.
`test/share_system_test.dart` re-measures the shipped WebP files and fails if a
stored value stops being enough; it also holds every plain colourway and pattern
colourway to 4.5:1 for the type.

## Photographs

`assets/images/share/*.webp` (27 files, long side ≤ 1600 px, ≈ 2.6 MB), credited
in `assets/images/share/CREDITS.md` and Settings → Photo credits. They come from
Unsplash (Unsplash License) and Wikimedia Commons (CC0). The Unsplash licence
forbids compiling its photos into a competing photo service: keep this a small
curated set, do not grow it into a catalogue. A CC BY-SA candidate was left out
because exported cards would have to carry its licence.

`kSharePhotos` (`share_photo_catalogue.dart`) is **generated** by
`scripts/gen_share_photo_catalogue.py` from the manifest; the WebP files by
`scripts/build_share_photos.py`. Do not hand-edit either.

## The video

The video frame is the same card. With a photograph, "slow zoom" on and a layout
other than *framed*, `AyahVideoExporter` draws the background once (`ShareLayer.background`),
the text as transparent stills (`ShareLayer.content`, one per verse, cut into
~1 s slices while the progress bar moves), and FFmpeg pushes the background in
slowly with `zoompan` and overlays the stills (`VideoEncodePlan.layeredCommand`).
Otherwise each still carries its background and the plain concat encode is used.
Highlighting is per ayah; there is no word-level timing in the app.
