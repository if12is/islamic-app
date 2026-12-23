import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon_tile.dart';
import '../../../../core/widgets/app_overlays.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../data/services/quran_local_service.dart';
import '../../domain/entities/hifz_item.dart';
import '../providers/hifz_provider.dart';
import '../widgets/hifz_progress_ring.dart';
import '../widgets/tilawa_cards.dart';
import 'hifz_quiz_page.dart';
import 'hifz_review_page.dart';
import '../controllers/recitation_session.dart';
import 'surah_reader_page.dart';

/// The memorisation desk: what is due today, everything being memorised, and
/// a way to add a new passage.
class HifzPage extends ConsumerWidget {
  const HifzPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(hifzProvider);
    final due = ref.watch(hifzDueProvider);

    return AppScaffold(
      showBack: true,
      titleWidget: Text(
        context.tr('hifz'),
        style: AppTextStyles.display(context, fontSize: 19),
      ),
      actions: [
        AppIconButton(
          tooltip: context.tr('hifz_quiz'),
          icon: Icons.quiz_outlined,
          onPressed:
              () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const HifzQuizPage()),
              ),
        ),
      ],
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: AppGlassButton(
        label: context.tr('hifz_add'),
        icon: Icons.add_rounded,
        style: AppButtonStyle.primary,
        onPressed: () => _addPassage(context, ref),
      ),
      body: items.when(
        loading: () => const Center(child: AppProgress.circular(size: 30)),
        error: (error, _) => Center(child: Text(error.toString())),
        data: (all) {
          if (all.isEmpty) {
            return _empty(context, ref);
          }

          return Builder(
            builder: (context) {
              final padding = AppScaffold.scrollPaddingOf(
                context,
              ).copyWith(bottom: 130);
              return ListView(
                padding: padding,
                children: [
                  TilawaEntrance(child: _dueCard(context, due, all.length)),
                  const SizedBox(height: AppSpacing.xl),
                  Padding(
                    padding: const EdgeInsetsDirectional.only(
                      start: 4,
                      end: 4,
                      bottom: AppSpacing.md,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            context.tr('hifz_all'),
                            style: AppTextStyles.display(context, fontSize: 17),
                          ),
                        ),
                        Text(
                          context
                              .tr('hifz_x_count')
                              .replaceAll(
                                '{n}',
                                localizeDigits(context, '${all.length}'),
                              ),
                          style: AppTextStyles.caption(context),
                        ),
                      ],
                    ),
                  ),
                  for (final (i, item) in all.indexed)
                    TilawaEntrance(
                      key: ValueKey(item.key),
                      delay: 60 * (i > 6 ? 6 : i),
                      child: _itemTile(context, ref, item),
                    ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Widget _empty(BuildContext context, WidgetRef ref) {
    final tokens = context.tokens;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: TilawaEntrance(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              HifzProgressRing(
                size: 112,
                strokeWidth: 6,
                value: 0.0,
                trackColor: tokens.brand.withValues(alpha: 0.16),
                child: Icon(
                  Icons.psychology_alt_outlined,
                  size: 44,
                  color: tokens.brand,
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              Text(
                context.tr('hifz_empty'),
                textAlign: TextAlign.center,
                style: AppTextStyles.body(context, color: tokens.inkMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dueCard(BuildContext context, List<HifzItem> due, int total) {
    final tokens = context.tokens;
    final upToDate = total - due.length;

    return AppCard(
      // The app's own surface with the brand washed over it when there is
      // something due, which is how every "this one is live" card is marked.
      accent: due.isEmpty ? null : tokens.brand.withValues(alpha: 0.09),
      padding: const EdgeInsets.all(AppSpacing.lg + 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              HifzProgressRing(
                size: 72,
                strokeWidth: 7,
                value: total == 0 ? 0 : upToDate / total,
                color: due.isEmpty ? tokens.brand : tokens.goldInk,
                child:
                    due.isEmpty
                        ? Icon(
                          Icons.check_rounded,
                          size: 30,
                          color: tokens.brand,
                        )
                        : Text(
                          localizeDigits(context, '${due.length}'),
                          style: AppTextStyles.display(context, fontSize: 24),
                        ),
              ),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr('hifz_due_today'),
                      style: AppTextStyles.display(context, fontSize: 18),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      due.isEmpty
                          ? context.tr('hifz_nothing_due')
                          : context.tr('hifz_due_desc'),
                      style: AppTextStyles.caption(context),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      context
                          .tr('hifz_x_up_to_date')
                          .replaceAll(
                            '{n}',
                            localizeDigits(context, '$upToDate'),
                          )
                          .replaceAll(
                            '{total}',
                            localizeDigits(context, '$total'),
                          ),
                      style: AppTextStyles.caption(
                        context,
                        fontSize: 12,
                        color: tokens.brand,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (due.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.lg),
            AppGlassButton(
              label: context.tr('hifz_start_review'),
              icon: Icons.play_arrow_rounded,
              style: AppButtonStyle.primary,
              expand: true,
              onPressed:
                  () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => HifzReviewPage(items: due),
                    ),
                  ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _itemTile(BuildContext context, WidgetRef ref, HifzItem item) {
    final tokens = context.tokens;
    final surah = QuranLocalService.surahInfo(item.surahNumber);
    final isDue = item.isDue(DateTime.now());

    return Dismissible(
      key: ValueKey(item.key),
      direction: DismissDirection.endToStart,
      background: Container(
        margin: const EdgeInsets.only(bottom: AppSpacing.sm),
        alignment: AlignmentDirectional.centerEnd,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
        decoration: BoxDecoration(
          color: tokens.danger.withValues(alpha: 0.18),
          borderRadius: AppRadii.lgAll,
        ),
        child: Icon(Icons.delete_outline_rounded, color: tokens.danger),
      ),
      onDismissed: (_) {
        HapticFeedback.mediumImpact();
        ref.read(hifzProvider.notifier).remove(item);
      },
      child: Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
        child: AppCard(
          padding: const EdgeInsetsDirectional.fromSTEB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
          ),
          // A tap opens the reader exactly at the passage.
          onTap:
              () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder:
                      (_) => SurahReaderPage(
                        surahNumber: item.surahNumber,
                        initialVerse: item.fromAyah,
                      ),
                ),
              ),
          accent: isDue ? tokens.brand.withValues(alpha: 0.09) : null,
          child: Row(
            children: [
              Semantics(
                label: context
                    .tr('hifz_x_reviews')
                    .replaceAll('{n}', '${item.reviews}'),
                child: HifzProgressRing(
                  size: 46,
                  strokeWidth: 4.5,
                  value: item.strength,
                  color: isDue ? tokens.goldInk : tokens.brand,
                  child: Text(
                    localizeDigits(context, '${item.reviews}'),
                    style: AppTextStyles.display(context, fontSize: 14),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${context.tr('surah_word')} ${surah.nameAr}',
                      style: AppTextStyles.display(context, fontSize: 16),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${context.tr('range_from')} '
                      '${localizeDigits(context, '${item.fromAyah}')}'
                      ' – ${localizeDigits(context, '${item.toAyah}')}'
                      ' · '
                      '${isDue ? context.tr('hifz_due_now') : '${context.tr('hifz_next_review')} ${localizeDigits(context, '${item.dueDate.day}/${item.dueDate.month}')}'}',
                      style: AppTextStyles.caption(
                        context,
                        fontSize: 12.5,
                        color: isDue ? tokens.brand : null,
                      ),
                    ),
                  ],
                ),
              ),
              AppIconButton(
                flat: true,
                tooltip: context.tr('hifz_x_recite'),
                icon: Icons.mic_none_rounded,
                color: tokens.brand,
                onPressed:
                    () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder:
                            (_) => SurahReaderPage(
                              surahNumber: item.surahNumber,
                              initialVerse: item.fromAyah,
                              recite: RecitationPassage(
                                item.surahNumber,
                                item.fromAyah,
                                item.toAyah,
                              ),
                            ),
                      ),
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Pick a surah and a verse range to memorise.
  Future<void> _addPassage(BuildContext context, WidgetRef ref) async {
    var surahNumber = 78;
    var fromAyah = 1;
    var toAyah = 5;

    final added = await AppSheet.show<bool>(
      context: context,
      title: context.tr('hifz_add'),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final tokens = context.tokens;
            final surah = QuranLocalService.surahInfo(surahNumber);
            final maxAyah = surah.versesCount;
            final preview = QuranLocalService.verse(surahNumber, fromAyah).text;

            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppSettingsSection(
                  children: [
                    AppListTile(
                      icon: Icons.menu_book_rounded,
                      title: context.tr('surah_word'),
                      subtitle:
                          '${localizeDigits(context, '${surah.id}')}. ${surah.nameAr}',
                      chevron: true,
                      onTap: () async {
                        final picked = await _pickSurah(context, surahNumber);
                        if (picked != null && picked != surahNumber) {
                          setSheetState(() {
                            surahNumber = picked;
                            fromAyah = 1;
                            toAyah = QuranLocalService.surahInfo(
                              picked,
                            ).versesCount.clamp(1, 5);
                          });
                        }
                      },
                    ),
                  ],
                ),
                _rangeRow(
                  context,
                  label: context.tr('range_from'),
                  value: fromAyah,
                  max: maxAyah,
                  onChanged:
                      (v) => setSheetState(() {
                        fromAyah = v;
                        if (toAyah < fromAyah) {
                          toAyah = fromAyah;
                        }
                      }),
                ),
                _rangeRow(
                  context,
                  label: context.tr('range_to'),
                  value: toAyah,
                  max: maxAyah,
                  onChanged:
                      (v) => setSheetState(() {
                        toAyah = v;
                        if (fromAyah > toAyah) {
                          fromAyah = toAyah;
                        }
                      }),
                ),
                const SizedBox(height: AppSpacing.sm),
                AppCard(
                  child: Text(
                    preview,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    textDirection: TextDirection.rtl,
                    style: AppTextStyles.quran(
                      context,
                      fontSize: 19,
                      height: 1.8,
                      color: tokens.ink,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                AppGlassButton(
                  label: context.tr('save'),
                  style: AppButtonStyle.primary,
                  expand: true,
                  onPressed: () => Navigator.of(sheetContext).pop(true),
                ),
              ],
            );
          },
        );
      },
    );

    if (added == true) {
      await ref
          .read(hifzProvider.notifier)
          .add(surahNumber: surahNumber, fromAyah: fromAyah, toAyah: toAyah);
    }
  }

  Widget _rangeRow(
    BuildContext context, {
    required String label,
    required int value,
    required int max,
    required ValueChanged<int> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Row(
        children: [
          SizedBox(
            width: 86,
            child: Text(
              '$label ${localizeDigits(context, '$value')}',
              style: AppTextStyles.caption(context, color: context.tokens.ink),
            ),
          ),
          Expanded(
            child: AppSlider(
              value: value.toDouble().clamp(1, max.toDouble()),
              min: 1,
              max: max.toDouble(),
              divisions: max > 1 ? max - 1 : null,
              onChanged: (v) => onChanged(v.round()),
            ),
          ),
        ],
      ),
    );
  }

  Future<int?> _pickSurah(BuildContext context, int current) {
    return AppSheet.show<int>(
      context: context,
      title: context.tr('surah_word'),
      size: AppSheetSize.expandable,
      padding: EdgeInsets.zero,
      builder: (sheetContext) => _SurahPicker(current: current),
    );
  }
}

/// Every surah in a flat list, filtered by what is typed.
class _SurahPicker extends StatefulWidget {
  const _SurahPicker({required this.current});

  final int current;

  @override
  State<_SurahPicker> createState() => _SurahPickerState();
}

class _SurahPickerState extends State<_SurahPicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final all = QuranLocalService.surahs();
    final needle = QuranLocalService.normalizeArabic(_query.trim());
    final shown = [
      for (final s in all)
        if (needle.isEmpty ||
            QuranLocalService.normalizeArabic(s.nameAr).contains(needle) ||
            '${s.id}' == needle)
          s,
    ];

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.page,
            0,
            AppSpacing.page,
            AppSpacing.sm,
          ),
          child: AppTextField(
            hintText: context.tr('surah_word'),
            prefixIcon: Icons.search_rounded,
            onChanged: (v) => setState(() => _query = v),
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.only(bottom: AppSpacing.xl),
            itemCount: shown.length,
            itemBuilder: (context, i) {
              final s = shown[i];
              final selected = s.id == widget.current;
              return AppListTile(
                dense: true,
                leading: AppIconTile(
                  selected ? Icons.check_rounded : Icons.menu_book_outlined,
                  role: AppIconRole.row,
                  selected: selected,
                ),
                title: '${localizeDigits(context, '${s.id}')}. ${s.nameAr}',
                onTap: () => Navigator.of(context).pop(s.id),
              );
            },
          ),
        ),
      ],
    );
  }
}
