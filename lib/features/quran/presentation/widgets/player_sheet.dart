import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_overlays.dart';
import '../../data/services/quran_local_service.dart';
import '../../data/services/reciter_catalogue.dart';
import '../../data/services/verse_reciters.dart';
import '../providers/quran_audio_provider.dart';
import '../providers/reader_settings_provider.dart';
import 'quran_section.dart';
import 'recitation_picker_sheet.dart';

/// Full playback controls: reciter, speed, repetition, and sleep timer.
///
/// The repeat range is expressed in verses of the passage the reader has open,
/// which is how memorisation actually works — "these three verses, ten times".
class PlayerSheet extends ConsumerStatefulWidget {
  const PlayerSheet({super.key, required this.verses});

  /// The passage currently open in the reader.
  final List<QuranVerse> verses;

  static Future<void> show(BuildContext context, List<QuranVerse> verses) {
    return AppSheet.show<void>(
      context: context,
      title: context.tr('player'),
      size: AppSheetSize.expandable,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.page,
        0,
        AppSpacing.page,
        0,
      ),
      builder: (_) => PlayerSheet(verses: verses),
    );
  }

  @override
  ConsumerState<PlayerSheet> createState() => _PlayerSheetState();
}

class _PlayerSheetState extends ConsumerState<PlayerSheet> {
  static const List<int> _repeatCounts = [1, 3, 5, 7, 10];
  static const List<int> _sleepMinutes = [15, 30, 45, 60];

  int _fromIndex = 0;
  int _toIndex = 0;
  int _repeatCount = 3;

  @override
  void initState() {
    super.initState();

    final audio = ref.read(quranAudioProvider);
    final current = audio.currentIndex ?? 0;
    _fromIndex = current.clamp(0, _maxIndex);
    _toIndex = (_fromIndex + 2).clamp(_fromIndex, _maxIndex);
  }

  int get _maxIndex => widget.verses.isEmpty ? 0 : widget.verses.length - 1;

  String _verseLabel(int index) {
    if (widget.verses.isEmpty) {
      return '-';
    }
    final verse = widget.verses[index.clamp(0, _maxIndex)];
    return '${verse.surahNameAr} ${verse.numberInSurah}';
  }

  @override
  Widget build(BuildContext context) {
    final audio = ref.watch(quranAudioProvider);
    final controller = ref.read(quranAudioProvider.notifier);
    final settings = ref.watch(readerSettingsProvider);
    final tokens = context.tokens;
    // A per-ayah voice names itself; a clipped whole-surah recording is named
    // by the catalogue. Either way the subtitle shows the reader's own choice
    // rather than whoever the fallback would have been.
    final reciter = VerseReciters.find(settings.reciterCode);
    final reciterLabel =
        reciter?.label ??
        (ReciterCatalogue.byId(
          settings.reciterCode,
          ReciterCatalogue.known,
        )?.label);

    return ListView(
      padding: const EdgeInsets.only(bottom: AppSpacing.xxl),
      children: [
        // Transport
        AppCard(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.lg,
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AppIconButton(
                    flat: true,
                    icon:
                        context.isAppRtl
                            ? Icons.skip_next_rounded
                            : Icons.skip_previous_rounded,
                    iconSize: 26,
                    tooltip: context.tr('previous'),
                    onPressed: audio.hasQueue ? controller.previous : null,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  AppGlassButton(
                    style: AppButtonStyle.primary,
                    height: 52,
                    icon:
                        audio.playing
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                    label:
                        audio.playing
                            ? context.tr('pause')
                            : context.tr('play'),
                    onPressed: () {
                      if (audio.hasQueue) {
                        controller.toggle();
                        return;
                      }
                      controller.playVerses(
                        widget.verses,
                        startIndex: _fromIndex,
                        reciterCode: settings.reciterCode,
                      );
                    },
                  ),
                  const SizedBox(width: AppSpacing.md),
                  AppIconButton(
                    flat: true,
                    icon:
                        context.isAppRtl
                            ? Icons.skip_previous_rounded
                            : Icons.skip_next_rounded,
                    iconSize: 26,
                    tooltip: context.tr('next'),
                    onPressed: audio.hasQueue ? controller.next : null,
                  ),
                  AppIconButton(
                    flat: true,
                    icon: Icons.stop_rounded,
                    iconSize: 24,
                    tooltip: context.tr('stop'),
                    onPressed: audio.hasQueue ? controller.stop : null,
                  ),
                ],
              ),
              if (audio.currentKey != null)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.sm),
                  child: Text(
                    audio.currentKey!,
                    style: AppTextStyles.caption(
                      context,
                      color: tokens.inkMuted,
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),

        // Speed
        QuranSection(
          title: context.tr('playback_speed'),
          child: QuranSliderCard(
            children: [
              QuranSliderRow(
                label: context.tr('playback_speed'),
                display: '${audio.speed.toStringAsFixed(2)}×',
                value: audio.speed.clamp(0.5, 2.0),
                min: 0.5,
                max: 2.0,
                divisions: 6,
                onChanged: controller.setSpeed,
              ),
            ],
          ),
        ),

        AppSettingsSection(
          children: [
            AppSwitchTile(
              icon: Icons.repeat_one_rounded,
              title: context.tr('repeat_verse'),
              subtitle: context.tr('repeat_verse_desc'),
              value: audio.repeatVerse,
              onChanged: controller.setRepeatVerse,
            ),
          ],
        ),

        // Repeat range
        QuranSection(
          title: context.tr('repeat_range'),
          footer: context.tr('repeat_range_desc'),
          child: AppCard(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.md,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _rangeSlider(
                  labelKey: 'range_from',
                  value: _fromIndex,
                  display: _verseLabel(_fromIndex),
                  onChanged:
                      (value) => setState(() {
                        _fromIndex = value;
                        if (_toIndex < _fromIndex) {
                          _toIndex = _fromIndex;
                        }
                      }),
                ),
                _rangeSlider(
                  labelKey: 'range_to',
                  value: _toIndex,
                  display: _verseLabel(_toIndex),
                  onChanged:
                      (value) => setState(() {
                        _toIndex = value;
                        if (_fromIndex > _toIndex) {
                          _fromIndex = _toIndex;
                        }
                      }),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  context.tr('repeat_times'),
                  style: AppTextStyles.body(
                    context,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: tokens.ink,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    for (final count in _repeatCounts)
                      AppChip(
                        selected: _repeatCount == count,
                        onChanged: (_) => setState(() => _repeatCount = count),
                        label: '$count×',
                      ),
                    AppChip(
                      selected: _repeatCount == 0,
                      onChanged: (_) => setState(() => _repeatCount = 0),
                      label: context.tr('repeat_endless'),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
                AppGlassButton(
                  expand: true,
                  style: AppButtonStyle.primary,
                  icon: Icons.repeat_rounded,
                  label: context.tr('start_repeat'),
                  onPressed:
                      widget.verses.isEmpty
                          ? null
                          : () {
                            controller.playRange(
                              widget.verses,
                              fromIndex: _fromIndex,
                              toIndex: _toIndex,
                              repeatCount: _repeatCount,
                              reciterCode: settings.reciterCode,
                            );
                            Navigator.of(context).pop();
                          },
                ),
                if (audio.isRepeatingRange)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.md),
                    child: Center(
                      child: Text(
                        '${audio.rangeLabel} · '
                        '${audio.repeatsDone}/${audio.repeatTarget}',
                        style: AppTextStyles.caption(
                          context,
                          color: tokens.brand,
                        ).copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),

        // Sleep timer
        QuranSection(
          title: context.tr('sleep_timer'),
          footer:
              audio.sleepTimerRemaining == null
                  ? null
                  : '${context.tr('sleep_timer')}: '
                      '${audio.sleepTimerRemaining!.inMinutes + 1} '
                      '${context.tr('minutes_short')}',
          child: Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              AppChip(
                selected: !audio.hasSleepTimer,
                onChanged: (_) => controller.setSleepTimer(null),
                label: context.tr('minutes_off'),
              ),
              for (final minutes in _sleepMinutes)
                AppChip(
                  selected: false,
                  onChanged:
                      (_) =>
                          controller.setSleepTimer(Duration(minutes: minutes)),
                  label: AppLocalizations.translate(
                    Localizations.localeOf(context).languageCode,
                    'minutes_value',
                    replacements: {'minutes': minutes.toString()},
                  ),
                ),
              AppChip(
                selected: audio.stopAtEndOfQueue,
                onChanged: (_) => controller.stopAtEndOfPassage(),
                label: context.tr('end_of_passage'),
              ),
            ],
          ),
        ),

        AppSettingsSection(
          children: [
            AppListTile(
              icon: Icons.record_voice_over_outlined,
              title: context.tr('reciter'),
              subtitle: reciterLabel,
              chevron: true,
              onTap: () async {
                final chosen = await RecitationPickerSheet.showVerse(
                  context,
                  selectedId: settings.reciterCode,
                  edition: settings.edition,
                  surahNumber:
                      widget.verses.isEmpty
                          ? null
                          : widget.verses.first.surahNumber,
                );
                if (chosen == null) {
                  return;
                }
                ref.read(readerSettingsProvider.notifier).setReciter(chosen.id);
                controller.setReciter(chosen.id);
              },
            ),
          ],
        ),
      ],
    );
  }

  Widget _rangeSlider({
    required String labelKey,
    required int value,
    required String display,
    required void Function(int value) onChanged,
  }) {
    return QuranSliderRow(
      label: context.tr(labelKey),
      display: display,
      value: value.toDouble().clamp(0, _maxIndex.toDouble()),
      min: 0,
      max: _maxIndex.toDouble().clamp(1, double.infinity),
      divisions: _maxIndex > 0 ? _maxIndex : 1,
      onChanged: (raw) => onChanged(raw.round()),
    );
  }
}
