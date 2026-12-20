import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/share/share_options_sheet.dart';
import '../../../../core/share/share_studio.dart';
import '../../../../core/share/share_style.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_overlays.dart';
import '../../../../shared/providers/share_style_provider.dart';
import '../../data/services/mushaf_reader.dart';
import '../../data/services/quran_local_service.dart';
import '../providers/share_translation_provider.dart';
import '../widgets/ayah_share_card.dart';

/// Share a verse — or up to ten in a row — as a picture.
class AyahSharePage extends ConsumerStatefulWidget {
  const AyahSharePage({super.key, required this.verse});

  final QuranVerse verse;

  static Future<void> open(BuildContext context, QuranVerse verse) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => AyahSharePage(verse: verse)),
    );
  }

  @override
  ConsumerState<AyahSharePage> createState() => _AyahSharePageState();
}

class _AyahSharePageState extends ConsumerState<AyahSharePage> {
  static const int _maxVerses = 10;

  late int _from = widget.verse.hafsVerseNumber;
  int _count = 1;
  bool _toldNoTranslation = false;

  int get _surah => widget.verse.surahNumber;
  int get _last => QuranLocalService.surahInfo(_surah).versesCount;
  int get _to => (_from + _count - 1).clamp(_from, _last);

  List<QuranVerse> get _verses {
    if (_from == widget.verse.hafsVerseNumber && _to == _from) {
      return [widget.verse];
    }
    return MushafReader.rangeOf(_surah, _from, _to);
  }

  String? _translationFor(Map<int, String> english) {
    if (english.isEmpty) {
      return null;
    }
    final parts = [
      for (var n = _from; n <= _to; n++)
        if (english[n] != null) english[n]!,
    ];
    return parts.isEmpty ? null : parts.join(' ');
  }

  void _change(ShareStyle next) =>
      ref.read(shareStyleProvider(ShareSurface.ayah).notifier).set(next);

  Future<void> _pickVerses() async {
    await AppSheet.show<void>(
      context: context,
      title: context.tr('share_verses'),
      builder:
          (sheetContext) => StatefulBuilder(
            builder: (sheetContext, setSheetState) {
              final tokens = sheetContext.tokens;
              final maxCount = (_last - _from + 1).clamp(1, _maxVerses);
              Widget row(
                String key,
                String display,
                double value,
                double min,
                double max,
                ValueChanged<double> on,
              ) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 96,
                        child: Text(
                          sheetContext.tr(key),
                          style: AppTextStyles.body(
                            sheetContext,
                            fontSize: 13.5,
                            color: tokens.ink,
                          ),
                        ),
                      ),
                      Expanded(
                        child: AppSlider(
                          value: value,
                          min: min,
                          max: max,
                          divisions: (max - min).round().clamp(1, 400),
                          onChanged: on,
                        ),
                      ),
                      SizedBox(
                        width: 40,
                        child: Text(
                          display,
                          textAlign: TextAlign.end,
                          style: AppTextStyles.caption(
                            sheetContext,
                            color: tokens.inkMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }

              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  row(
                    'share_from_verse',
                    localizeDigits(sheetContext, '$_from'),
                    _from.toDouble(),
                    1,
                    _last.toDouble(),
                    (v) {
                      setState(() => _from = v.round());
                      setSheetState(() {});
                    },
                  ),
                  if (maxCount > 1)
                    row(
                      'share_verse_count',
                      localizeDigits(
                        sheetContext,
                        '${_count.clamp(1, maxCount)}',
                      ),
                      _count.clamp(1, maxCount).toDouble(),
                      1,
                      maxCount.toDouble(),
                      (v) {
                        setState(() => _count = v.round());
                        setSheetState(() {});
                      },
                    ),
                ],
              );
            },
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final style = ref.watch(shareStyleProvider(ShareSurface.ayah));
    final verses = _verses;

    Map<int, String> english = const {};
    var loading = false;
    if (style.showTranslation) {
      final async = ref.watch(shareTranslationProvider(_surah));
      english = async.value ?? const {};
      loading = async.isLoading;
      if (async.hasValue && english.isEmpty && !_toldNoTranslation) {
        _toldNoTranslation = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            AppToast.show(context, context.tr('share_translation_unavailable'));
          }
        });
      }
    }
    final translation = style.showTranslation ? _translationFor(english) : null;

    final name =
        'ayah_${_surah}_${verses.first.numberInSurah}'
        '${verses.length > 1 ? '-${verses.last.numberInSurah}' : ''}.png';

    return ShareStudio(
      titleKey: 'share_image',
      style: style,
      onStyleChanged: _change,
      busy: loading,
      options: const ShareOptions(
        translation: true,
        source: true,
        ornament: true,
      ),
      chips: [
        ShareControlChip(
          icon: Icons.format_list_numbered_rounded,
          label:
              verses.length > 1
                  ? '${localizeDigits(context, '${verses.first.numberInSurah}')}–${localizeDigits(context, '${verses.last.numberInSurah}')}'
                  : localizeDigits(context, '${verses.first.numberInSurah}'),
          onTap: _pickVerses,
        ),
      ],
      cards: [
        ShareStudioCard(
          fileName: name,
          size: style.ratio.size,
          build:
              (context, s) => AyahShareCard(
                verses: verses,
                style: s,
                translation: translation,
              ),
        ),
      ],
    );
  }
}
