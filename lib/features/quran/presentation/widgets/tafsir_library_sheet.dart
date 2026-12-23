import 'package:flutter/material.dart';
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
import '../../data/services/tafsir_service.dart';
import '../../domain/quran_enc.dart';
import '../../domain/word_meaning.dart';
import '../providers/tafsir_library_provider.dart';

/// What can be read with no connection, and what to bring down so it can.
class TafsirLibrarySheet extends ConsumerWidget {
  const TafsirLibrarySheet({super.key});

  static Future<void> show(BuildContext context) => AppSheet.show<void>(
    context: context,
    size: AppSheetSize.expandable,
    title: context.tr('tafsir_library'),
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
    builder: (_) => const TafsirLibrarySheet(),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(tafsirLibraryProvider);
    final notifier = ref.read(tafsirLibraryProvider.notifier);
    final tokens = context.tokens;
    final rtl = context.isAppRtl;
    final onlineOnly = [
      for (final edition in TafsirService.editions)
        if (edition.work == null) rtl ? edition.nameAr : edition.nameEn,
    ];

    return ListView(
      padding: const EdgeInsets.only(bottom: AppSpacing.xxl),
      children: [
        _heading(context, 'tafsir_library_offline'),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: Column(
            children: [
              _Row(
                icon: Icons.auto_stories_outlined,
                title: context.tr('word_meanings'),
                detail:
                    '${rtl ? WordMeanings.sourceAr : WordMeanings.sourceEn}'
                    ' · ${context.tr('tafsir_library_built_in')}',
                action: Icon(
                  Icons.check_circle_rounded,
                  color: tokens.brand,
                  semanticLabel: context.tr('tafsir_library_saved'),
                ),
              ),
              for (final work in QuranEncWork.all) ...[
                Divider(height: 1, color: tokens.line),
                _workRow(
                  context,
                  work,
                  entries[work.key] ?? const LibraryEntry(),
                  notifier,
                ),
              ],
            ],
          ),
        ),
        _heading(context, 'tafsir_library_online'),
        AppCard(
          child: Text(
            onlineOnly.join(' · '),
            style: AppTextStyles.body(context, fontSize: 15, color: tokens.ink),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Text(
          context.tr('tafsir_library_note'),
          textAlign: TextAlign.center,
          style: AppTextStyles.caption(
            context,
            fontSize: 12,
            color: tokens.inkFaint,
          ),
        ),
      ],
    );
  }

  Widget _heading(BuildContext context, String key) => Padding(
    padding: const EdgeInsets.fromLTRB(
      AppSpacing.xs,
      AppSpacing.md,
      AppSpacing.xs,
      AppSpacing.sm,
    ),
    child: Text(
      context.tr(key),
      style: AppTextStyles.display(
        context,
        fontSize: 16,
        color: context.tokens.goldInk,
      ),
    ),
  );

  Widget _workRow(
    BuildContext context,
    QuranEncWork work,
    LibraryEntry entry,
    TafsirLibraryNotifier notifier,
  ) {
    final rtl = context.isAppRtl;
    final name = rtl ? work.nameAr : work.nameEn;
    final size = localizeDigits(
      context,
      '${work.megabytes.toStringAsFixed(1)} ${context.tr('megabytes_short')}',
    );
    final String detail;
    final Widget action;
    if (entry.isDownloading) {
      // All of it is here once it reads 100; what is left is checking it and
      // putting it away.
      detail =
          entry.progress! >= 1
              ? context.tr('tafsir_library_saving')
              : '${context.tr('tafsir_library_downloading')} '
                  '${localizeDigits(context, '${(entry.progress! * 100).floor()}')}%';
      action = AppIconButton(
        icon: Icons.close_rounded,
        tooltip: '${context.tr('cancel')} — $name',
        flat: true,
        onPressed: () => notifier.cancel(work.key),
      );
    } else if (entry.updateTo != null) {
      detail =
          '${context.tr('tafsir_library_update')} '
          '${localizeDigits(context, entry.updateTo!)} · $size';
      action = _button(
        context,
        'tafsir_library_update_action',
        name,
        () => notifier.download(work.key),
      );
    } else if (entry.isInstalled) {
      detail =
          '${rtl ? work.publisherAr : work.publisherEn} · '
          '${context.tr('tafsir_library_saved')}';
      action = AppIconButton(
        icon: Icons.delete_outline_rounded,
        tooltip: '${context.tr('delete')} — $name',
        color: context.tokens.inkFaint,
        flat: true,
        onPressed: () => _confirmRemove(context, work, name, notifier),
      );
    } else {
      detail =
          entry.failed
              ? context.tr('tafsir_library_failed')
              : '${rtl ? work.publisherAr : work.publisherEn} · $size';
      action = _button(
        context,
        entry.failed ? 'retry' : 'tafsir_library_download',
        name,
        () => notifier.download(work.key),
      );
    }
    return _Row(
      icon:
          work == QuranEncWork.saheeh
              ? Icons.translate_rounded
              : Icons.menu_book_outlined,
      title: name,
      detail: detail,
      progress: entry.progress,
      action: action,
    );
  }

  Widget _button(
    BuildContext context,
    String key,
    String name,
    VoidCallback onPressed,
  ) => AppGlassButton(
    style: AppButtonStyle.primary,
    label: context.tr(key),
    semanticLabel: '${context.tr(key)} — $name',
    onPressed: onPressed,
  );

  Future<void> _confirmRemove(
    BuildContext context,
    QuranEncWork work,
    String name,
    TafsirLibraryNotifier notifier,
  ) async {
    final confirmed = await AppDialog.confirm(
      context: context,
      title: name,
      message: context.tr('tafsir_library_delete_body'),
      confirmLabel: context.tr('delete'),
      destructive: true,
    );
    if (confirmed) {
      await notifier.remove(work.key);
    }
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.title,
    required this.detail,
    required this.action,
    this.progress,
  });

  final IconData icon;
  final String title;
  final String detail;
  final Widget action;
  final double? progress;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Row(
        children: [
          AppIconTile(icon),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTextStyles.body(
                    context,
                    fontSize: 15.5,
                    height: 1.6,
                    fontWeight: FontWeight.w700,
                    color: tokens.ink,
                  ),
                ),
                Text(
                  detail,
                  style: AppTextStyles.caption(
                    context,
                    fontSize: 12.5,
                    color: tokens.inkFaint,
                  ),
                ),
                if (progress != null) ...[
                  const SizedBox(height: AppSpacing.xs),
                  LayoutBuilder(
                    builder:
                        (_, constraints) => AppProgress.linear(
                          value: progress,
                          height: 5,
                          minWidth: constraints.maxWidth,
                        ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          action,
        ],
      ),
    );
  }
}
