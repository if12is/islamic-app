import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/app_logger.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_overlays.dart';
import '../../../../core/widgets/app_section.dart';
import '../../data/services/mushaf_service.dart';
import '../../domain/entities/riwaya.dart';
import '../providers/quran_audio_provider.dart';
import '../providers/reader_settings_provider.dart';
import 'mushaf_ornament.dart';
import 'recitation_picker_sheet.dart';
import 'tajweed_text.dart';

/// The reading control panel: typography, surface, motion, and reciter.
///
/// Everything here previews live against the verse sample at the top, so the
/// reader can see the effect before closing the sheet.
class ReaderSettingsSheet extends ConsumerWidget {
  const ReaderSettingsSheet({super.key});

  static Future<void> show(BuildContext context) {
    return AppSheet.show<void>(
      context: context,
      title: context.tr('reader_settings'),
      size: AppSheetSize.expandable,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.page,
        0,
        AppSpacing.page,
        0,
      ),
      builder: (_) => const ReaderSettingsSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(readerSettingsProvider);
    final notifier = ref.read(readerSettingsProvider.notifier);
    final palette = settings.paletteFor(context);

    return ListView(
      padding: const EdgeInsets.only(bottom: AppSpacing.xxl),
      children: [
        const _RiwayaSection(),
        const SizedBox(height: AppSpacing.lg),
        _preview(context, settings, palette),
        const SizedBox(height: AppSpacing.lg),

        if (!context.isAppRtl) ...[
          _Section(
            titleKey: 'quran_verse_language',
            footerKey: 'quran_verse_english_hint',
            child: PillSelector<VerseLanguage>(
              value: settings.verseLanguage,
              onChanged: notifier.setVerseLanguage,
              options: [
                PillOption(
                  value: VerseLanguage.arabic,
                  label: context.tr('quran_verse_arabic'),
                ),
                PillOption(
                  value: VerseLanguage.english,
                  label: context.tr('quran_verse_english'),
                ),
              ],
            ),
          ),
        ],

        _Section(
          titleKey: 'reader_view_mode',
          child: PillSelector<ReaderViewMode>(
            value: settings.viewMode,
            onChanged: notifier.setViewMode,
            options: [
              PillOption(
                value: ReaderViewMode.continuous,
                label: context.tr('view_continuous'),
                icon: Icons.view_stream_rounded,
              ),
              PillOption(
                value: ReaderViewMode.pages,
                label: context.tr('view_pages'),
                icon: Icons.auto_stories_rounded,
              ),
            ],
          ),
        ),

        _Section(
          titleKey: 'reader_font',
          child: PillSelector<ReaderFont>(
            value: settings.font,
            onChanged: notifier.setFont,
            options: [
              PillOption(
                value: ReaderFont.amiriQuran,
                label: context.tr('font_amiri'),
              ),
              PillOption(
                value: ReaderFont.scheherazade,
                label: context.tr('font_scheherazade'),
              ),
              PillOption(
                value: ReaderFont.cairo,
                label: context.tr('font_cairo'),
              ),
            ],
          ),
        ),

        _Section(
          titleKey: 'text_size',
          child: AppCard(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.sm,
            ),
            child: Column(
              children: [
                _slider(
                  context,
                  labelKey: 'font_size',
                  value: settings.fontSize,
                  min: 18,
                  max: 56,
                  divisions: 19,
                  display: settings.fontSize.round().toString(),
                  onChanged: notifier.setFontSize,
                ),
                _slider(
                  context,
                  labelKey: 'line_spacing',
                  value: settings.lineHeight,
                  min: 1.6,
                  max: 3.4,
                  divisions: 18,
                  display: settings.lineHeight.toStringAsFixed(1),
                  onChanged: notifier.setLineHeight,
                ),
                _slider(
                  context,
                  labelKey: 'page_margins',
                  value: settings.horizontalPadding,
                  min: 8,
                  max: 48,
                  divisions: 10,
                  display: settings.horizontalPadding.round().toString(),
                  onChanged: notifier.setHorizontalPadding,
                ),
              ],
            ),
          ),
        ),

        _Section(
          titleKey: 'reading_theme',
          // Seven pages: a grid of four across, not a row too narrow to read.
          child: LayoutBuilder(
            builder: (context, constraints) {
              const gap = AppSpacing.sm;
              final columns = constraints.maxWidth < 300 ? 3 : 4;
              final width =
                  (constraints.maxWidth - gap * (columns - 1)) / columns;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final theme in ReaderTheme.values)
                    SizedBox(
                      width: width,
                      child: _themeSwatch(context, ref, settings, theme),
                    ),
                ],
              );
            },
          ),
        ),

        _Section(
          titleKey: 'title_style',
          child: _TitleStyles(settings: settings),
        ),

        AppSettingsSection(
          children: [
            AppSwitchTile(
              title: context.tr('show_verse_numbers'),
              value: settings.showVerseNumbers,
              onChanged: notifier.setShowVerseNumbers,
            ),
            AppSwitchTile(
              title: context.tr('show_tajweed'),
              subtitle: context.tr('show_tajweed_desc'),
              value: settings.showTajweed,
              onChanged: notifier.setShowTajweed,
            ),
            if (settings.showTajweed)
              AppListTile(
                icon: Icons.palette_outlined,
                title: context.tr('tajweed_key'),
                chevron: true,
                onTap:
                    () => TajweedKeySheet.show(
                      context,
                      isDark: settings.paletteFor(context).isDark,
                    ),
              ),
            AppSwitchTile(
              title: context.tr('word_meanings'),
              subtitle: context.tr('word_meanings_desc'),
              value: settings.showWordMeanings,
              onChanged: notifier.setShowWordMeanings,
            ),
            AppSwitchTile(
              title: context.tr('swipe_next_surah'),
              subtitle: context.tr('swipe_next_surah_desc'),
              value: settings.swipeToNextSurah,
              onChanged: notifier.setSwipeToNextSurah,
            ),
            AppSwitchTile(
              title: context.tr('keep_screen_on'),
              subtitle: context.tr('keep_screen_on_desc'),
              value: settings.keepScreenOn,
              onChanged: notifier.setKeepScreenOn,
            ),
            AppSwitchTile(
              title: context.tr('lock_brightness'),
              value: settings.brightnessOverride != null,
              onChanged:
                  (value) => notifier.setBrightnessOverride(value ? 0.6 : null),
            ),
          ],
        ),
        if (settings.brightnessOverride != null)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.lg),
            child: AppCard(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.sm,
              ),
              child: _slider(
                context,
                labelKey: 'brightness',
                value: settings.brightnessOverride!,
                min: 0.05,
                max: 1.0,
                divisions: 19,
                display: '${(settings.brightnessOverride! * 100).round()}%',
                onChanged: notifier.setBrightnessOverride,
              ),
            ),
          ),

        _Section(
          titleKey: 'auto_scroll_speed',
          child: AppCard(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.sm,
            ),
            child: _slider(
              context,
              labelKey: 'auto_scroll_speed',
              value: settings.autoScrollSpeed,
              min: 0.2,
              // The top of the old range was still a crawl on a long surah.
              max: 8.0,
              divisions: 39,
              display: '${settings.autoScrollSpeed.toStringAsFixed(1)}×',
              onChanged: notifier.setAutoScrollSpeed,
            ),
          ),
        ),

        ReciterChooser(
          selectedId: settings.reciterCode,
          edition: settings.edition,
          onSelected: (voice) {
            notifier.setReciter(voice.id);
            ref.read(quranAudioProvider.notifier).setReciter(voice.id);
          },
        ),

        const SizedBox(height: AppSpacing.lg),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppGlassButton(
            label: context.tr('reset_defaults'),
            icon: Icons.restart_alt_rounded,
            style: AppButtonStyle.quiet,
            onPressed: notifier.resetToDefaults,
          ),
        ),
      ],
    );
  }

  Widget _preview(
    BuildContext context,
    ReaderSettings settings,
    ReaderPalette palette,
  ) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: settings.horizontalPadding,
        vertical: AppSpacing.lg,
      ),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: AppRadii.lgAll,
        border: Border.all(color: palette.accent.withValues(alpha: 0.28)),
      ),
      child: Text(
        'وَنُنَزِّلُ مِنَ الْقُرْآنِ مَا هُوَ شِفَاءٌ وَرَحْمَةٌ لِلْمُؤْمِنِينَ',
        textAlign: TextAlign.center,
        textDirection: TextDirection.rtl,
        style: TextStyle(
          fontFamily: settings.font.family,
          fontSize: settings.fontSize,
          height: settings.lineHeight,
          color: palette.text,
        ),
      ),
    );
  }

  Widget _slider(
    BuildContext context, {
    required String labelKey,
    required double value,
    required double min,
    required double max,
    required int divisions,
    required String display,
    required void Function(double value) onChanged,
  }) {
    final tokens = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.sm),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  context.tr(labelKey),
                  style: AppTextStyles.body(
                    context,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: tokens.ink,
                  ),
                ),
              ),
              Text(
                display,
                style: AppTextStyles.body(
                  context,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: tokens.brand,
                ),
              ),
            ],
          ),
        ),
        AppSlider(
          value: value,
          min: min,
          max: max,
          divisions: divisions,
          onChanged: onChanged,
        ),
      ],
    );
  }

  Widget _themeSwatch(
    BuildContext context,
    WidgetRef ref,
    ReaderSettings settings,
    ReaderTheme theme,
  ) {
    final tokens = context.tokens;
    final palette = ReaderSettings.paletteOf(theme, context);
    final selected = settings.theme == theme;

    return Semantics(
      button: true,
      selected: selected,
      label: context.tr('reading_theme_${theme.name}'),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => ref.read(readerSettingsProvider.notifier).setTheme(theme),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            AnimatedContainer(
              duration: AppMotion.base,
              curve: AppMotion.enter,
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.sm,
                AppSpacing.sm,
                AppSpacing.sm,
                AppSpacing.sm,
              ),
              decoration: BoxDecoration(
                color: palette.background,
                borderRadius: AppRadii.mdAll,
                border: Border.all(
                  color: selected ? tokens.brand : tokens.line,
                  width: selected ? 2.5 : 1,
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // A miniature page: its ornament colours and a few lines of text.
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(AppSpacing.xs + 2),
                    decoration: BoxDecoration(
                      color: palette.surface,
                      borderRadius: AppRadii.smAll,
                    ),
                    child: ReaderThemeSwatch(palette: palette, theme: theme),
                  ),
                  const SizedBox(height: 6),
                  SizedBox(
                    width: double.infinity,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        context.tr('reading_theme_${theme.name}'),
                        maxLines: 1,
                        style: AppTextStyles.caption(
                          context,
                          fontSize: 11.5,
                          color: palette.text,
                        ).copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // The tick sits on the page's corner, so every label keeps its size.
            if (selected)
              PositionedDirectional(
                top: -5,
                end: -5,
                child: Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: tokens.brand,
                    border: Border.all(color: palette.background, width: 2),
                  ),
                  child: Icon(
                    Icons.check_rounded,
                    size: 12,
                    color: tokens.isDark ? tokens.ground : tokens.surfaceRaised,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A titled group in the settings panel.
class _Section extends StatelessWidget {
  const _Section({required this.titleKey, required this.child, this.footerKey});

  final String titleKey;
  final String? footerKey;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(
              start: AppSpacing.xs,
              bottom: AppSpacing.sm,
            ),
            child: Text(
              context.tr(titleKey),
              style: AppTextStyles.caption(
                context,
                fontSize: 12.5,
                color: tokens.inkMuted,
              ).copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          child,
          if (footerKey != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: Text(
                context.tr(footerKey!),
                style: AppTextStyles.caption(context, color: tokens.inkFaint),
              ),
            ),
        ],
      ),
    );
  }
}

/// How many of a fetched mushaf's 114 surahs are already on this device.
String _mushafOnDeviceLine(BuildContext context, int done) {
  return AppLocalizations.translate(
    Localizations.localeOf(context).languageCode,
    'mushaf_on_device',
    replacements: {
      'done': localizeDigits(context, '$done'),
      'total': localizeDigits(context, '114'),
    },
  );
}

/// The reading switch. It sits above font and spacing because it changes
/// the words on the page, not only how they look.
class _RiwayaSection extends ConsumerStatefulWidget {
  const _RiwayaSection();

  @override
  ConsumerState<_RiwayaSection> createState() => _RiwayaSectionState();
}

class _RiwayaSectionState extends ConsumerState<_RiwayaSection> {
  int? _cached;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refreshCount());
  }

  Future<void> _refreshCount() async {
    final edition = ref.read(readerSettingsProvider).edition;
    if (!MushafService.supports(edition)) {
      if (mounted) {
        setState(() => _cached = null);
      }
      return;
    }
    try {
      final count = await MushafService.cachedCount(edition);
      if (mounted) {
        setState(() => _cached = count);
      }
    } catch (e) {
      AppLogger.warning('Could not count cached mushaf surahs: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(readerSettingsProvider);
    final notifier = ref.read(readerSettingsProvider.notifier);
    final tokens = context.tokens;

    ref.listen<MushafEdition>(
      readerSettingsProvider.select((value) => value.edition),
      (previous, next) => _refreshCount(),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(
            start: AppSpacing.xs,
            bottom: AppSpacing.sm,
          ),
          child: Text(
            context.tr('riwaya'),
            style: AppTextStyles.caption(
              context,
              fontSize: 12.5,
              color: tokens.inkMuted,
            ).copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        for (final edition in MushafEdition.values) ...[
          _RiwayaCard(
            edition: edition,
            selected: settings.edition == edition,
            onTap: () => notifier.setEdition(edition),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        if (MushafService.supports(settings.edition) && _cached != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: Text(
              _mushafOnDeviceLine(context, _cached!),
              style: AppTextStyles.caption(context, color: tokens.inkMuted),
            ),
          ),
      ],
    );
  }
}

class _RiwayaCard extends StatelessWidget {
  const _RiwayaCard({
    required this.edition,
    required this.selected,
    required this.onTap,
  });

  final MushafEdition edition;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    // Keyed off the edition's own id so adding a reading is one enum value and
    // one string, not another branch in a conditional that quietly shows the
    // wrong note for anything it has not been taught.
    final note = context.tr('riwaya_${edition.id}_note');

    return Semantics(
      selected: selected,
      child: AppCard(
        raised: selected,
        accent: selected ? tokens.brandSoft : null,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            children: [
              Icon(
                selected ? Icons.check_circle_rounded : Icons.circle_outlined,
                size: 28,
                color: selected ? tokens.brand : tokens.inkFaint,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      edition.nameAr,
                      textDirection: TextDirection.rtl,
                      style: AppTextStyles.body(
                        context,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: tokens.ink,
                      ),
                    ),
                    Text(
                      note,
                      style: AppTextStyles.caption(
                        context,
                        fontSize: 14,
                        color: tokens.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The choice of surah title shape: automatic (by page colour), each shape on
/// its own, or the plain arch — each as a miniature in the current page's
/// colours.
class _TitleStyles extends ConsumerWidget {
  const _TitleStyles({required this.settings});

  final ReaderSettings settings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.tokens;
    final palette = settings.paletteFor(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = AppSpacing.sm;
        final columns = constraints.maxWidth < 300 ? 2 : 3;
        final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final style in ReaderTitleStyle.values)
              SizedBox(
                width: width,
                child: Semantics(
                  button: true,
                  selected: settings.titleStyle == style,
                  label: context.tr('title_style_${style.name}'),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap:
                        () => ref
                            .read(readerSettingsProvider.notifier)
                            .setTitleStyle(style),
                    child: AnimatedContainer(
                      duration: AppMotion.base,
                      curve: AppMotion.enter,
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      decoration: BoxDecoration(
                        color: palette.surface,
                        borderRadius: AppRadii.mdAll,
                        border: Border.all(
                          color:
                              settings.titleStyle == style
                                  ? tokens.brand
                                  : tokens.line,
                          width: settings.titleStyle == style ? 2.5 : 1,
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TitleStyleSwatch(
                            palette: palette,
                            shape: MushafTitleShape.resolve(
                              style,
                              settings.theme,
                            ),
                            height: 34,
                          ),
                          const SizedBox(height: 6),
                          SizedBox(
                            width: double.infinity,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                context.tr('title_style_${style.name}'),
                                maxLines: 1,
                                style: AppTextStyles.caption(
                                  context,
                                  fontSize: 11.5,
                                  color: palette.text,
                                ).copyWith(fontWeight: FontWeight.w700),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
