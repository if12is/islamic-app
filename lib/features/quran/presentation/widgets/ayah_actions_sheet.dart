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
import '../../data/bookmark_store.dart';
import '../../data/services/quran_local_service.dart';
import '../providers/bookmarks_provider.dart';
import '../providers/hifz_provider.dart';
import '../providers/reader_settings_provider.dart';
import '../pages/ayah_video_studio_page.dart';
import '../pages/recitation_page.dart';
import 'ayah_share_card.dart';
import 'tafsir_sheet.dart';

/// Everything you can do with a single verse.
///
/// Opened by a long press, which is why a plain tap can stay a plain tap:
/// selecting a verse no longer silently overwrites the saved bookmark.
class AyahActionsSheet extends ConsumerStatefulWidget {
  const AyahActionsSheet({
    super.key,
    required this.verse,
    required this.onPlayFromHere,
  });

  final QuranVerse verse;
  final VoidCallback onPlayFromHere;

  static Future<void> show(
    BuildContext context, {
    required QuranVerse verse,
    required VoidCallback onPlayFromHere,
  }) {
    return AppSheet.show<void>(
      context: context,
      title:
          '${context.tr('surah_word')} ${verse.surahNameAr} · '
          '${context.tr('ayah_word')} '
          '${localizeDigits(context, '${verse.numberInSurah}')}',
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.page,
        0,
        AppSpacing.page,
        AppSpacing.lg,
      ),
      builder:
          (_) => AyahActionsSheet(verse: verse, onPlayFromHere: onPlayFromHere),
    );
  }

  @override
  ConsumerState<AyahActionsSheet> createState() => _AyahActionsSheetState();
}

class _AyahActionsSheetState extends ConsumerState<AyahActionsSheet> {
  QuranBookmark? _bookmark;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadBookmark();
  }

  Future<void> _loadBookmark() async {
    final store = ref.read(bookmarkStoreProvider);
    final found = await store.find(
      widget.verse.surahNumber,
      widget.verse.hafsVerseNumber,
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _bookmark = found;
      _loading = false;
    });
  }

  Future<void> _toggleBookmark() async {
    final notifier = ref.read(bookmarksProvider.notifier);
    if (_bookmark != null) {
      await notifier.remove(
        widget.verse.surahNumber,
        // Stored in Hafs, so removed by the same address it was saved under.
        widget.verse.hafsVerseNumber,
      );
      if (mounted) {
        setState(() => _bookmark = null);
        _toast(context.tr('bookmark_removed'));
      }
      return;
    }

    await notifier.save(verse: widget.verse);
    await _loadBookmark();
    if (mounted) {
      _toast(context.tr('bookmark_added'));
    }
  }

  Future<void> _setTag(BookmarkTag tag) async {
    await ref
        .read(bookmarksProvider.notifier)
        .save(verse: widget.verse, tag: tag, note: _bookmark?.note ?? '');
    await _loadBookmark();
  }

  Future<void> _editNote() async {
    final controller = TextEditingController(text: _bookmark?.note ?? '');
    final saved = await AppDialog.show<bool>(
      context: context,
      title: context.tr('add_note'),
      content: AppTextField(
        controller: controller,
        maxLines: 4,
        minLines: 3,
        autofocus: true,
        hintText: context.tr('note_hint'),
      ),
      actions: [
        AppDialogAction<bool>(label: context.tr('cancel'), value: false),
        AppDialogAction<bool>(
          label: context.tr('save'),
          value: true,
          isPrimary: true,
        ),
      ],
    );

    if (saved == true) {
      await ref
          .read(bookmarksProvider.notifier)
          .save(
            verse: widget.verse,
            tag: _bookmark?.tag ?? BookmarkTag.reflect,
            note:
                controller.text.trim().length > 500
                    ? controller.text.trim().substring(0, 500)
                    : controller.text.trim(),
          );
      await _loadBookmark();
      if (mounted) {
        _toast(context.tr('note_saved'));
      }
    }
    controller.dispose();
  }

  Future<void> _shareImage() async {
    final style = await AppSheet.show<AyahCardStyle>(
      context: context,
      title: context.tr('choose_card_style'),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.page,
        0,
        AppSpacing.page,
        AppSpacing.lg,
      ),
      builder:
          (sheetContext) => AppSettingsSection(
            children: [
              for (final style in AyahCardStyle.values)
                AppListTile(
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(40 / 3),
                      gradient: _previewGradient(style),
                    ),
                  ),
                  title: sheetContext.tr('card_style_${style.name}'),
                  chevron: true,
                  onTap: () => Navigator.of(sheetContext).pop(style),
                ),
            ],
          ),
    );

    if (style == null) {
      return;
    }

    final font = ref.read(readerSettingsProvider).font;
    if (mounted) {
      _toast(context.tr('preparing_image'));
    }

    final ok = await AyahSharing.shareImage(
      verse: widget.verse,
      style: style,
      font: font,
    );

    if (!ok && mounted) {
      _toast(context.tr('share_failed'));
    }
  }

  LinearGradient _previewGradient(AyahCardStyle style) {
    switch (style) {
      case AyahCardStyle.emerald:
        return const LinearGradient(
          colors: [Color(0xFF07231A), Color(0xFF0B6B4F)],
        );
      case AyahCardStyle.night:
        return const LinearGradient(
          colors: [Color(0xFF0B0F14), Color(0xFF1B2430)],
        );
      case AyahCardStyle.parchment:
        return const LinearGradient(
          colors: [Color(0xFFF6ECD8), Color(0xFFE6D2AE)],
        );
    }
  }

  void _toast(String message) {
    AppToast.show(context, message);
  }

  @override
  Widget build(BuildContext context) {
    final verse = widget.verse;
    final settings = ref.watch(readerSettingsProvider);
    final tokens = context.tokens;
    final isBookmarked = _bookmark != null;

    final actions = <_Action>[
      _Action(
        icon: Icons.menu_book_rounded,
        labelKey: 'tafsir',
        onTap: () {
          Navigator.of(context).pop();
          TafsirSheet.show(context, verse);
        },
      ),
      _Action(
        icon:
            isBookmarked
                ? Icons.bookmark_rounded
                : Icons.bookmark_border_rounded,
        labelKey: isBookmarked ? 'remove_bookmark' : 'add_bookmark',
        tone: isBookmarked ? AppIconTone.accent : AppIconTone.brand,
        selected: isBookmarked,
        onTap: _loading ? null : _toggleBookmark,
      ),
      _Action(
        icon: Icons.edit_note_rounded,
        labelKey: 'add_note',
        onTap: _editNote,
      ),
      _Action(
        icon: Icons.mic_none_rounded,
        labelKey: 'recite_title',
        onTap: () {
          Navigator.of(context).pop();
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder:
                  // Hafs, like everything handed to another screen: the number
                  // on this page is the reading's own, and every screen that
                  // takes a verse reference reads it as Hafs.
                  (_) => RecitationPage(
                    surahNumber: verse.surahNumber,
                    fromAyah: verse.hafsVerseNumber,
                    toAyah: verse.hafsVerseNumber,
                  ),
            ),
          );
        },
      ),
      _Action(
        icon: Icons.psychology_alt_outlined,
        labelKey: 'hifz_add_verse',
        onTap: () async {
          final message = context.tr('hifz_added');
          await ref
              .read(hifzProvider.notifier)
              .add(
                surahNumber: verse.surahNumber,
                // Stored in Hafs, and read back in Hafs by the review screen.
                // Saving the Warsh number here would come back a verse or two
                // out.
                fromAyah: verse.hafsVerseNumber,
                toAyah: verse.hafsVerseNumber,
              );
          if (!mounted) {
            return;
          }
          _toast(message);
        },
      ),
      _Action(
        icon: Icons.copy_rounded,
        labelKey: 'copy',
        onTap: () async {
          final message = context.tr('copied');
          await Clipboard.setData(
            ClipboardData(
              text:
                  '${verse.text}\n﴿ ${verse.surahNameAr} — '
                  '${verse.numberInSurah} ﴾',
            ),
          );
          if (!mounted) {
            return;
          }
          _toast(message);
        },
      ),
      _Action(
        icon: Icons.ios_share_rounded,
        labelKey: 'share_text',
        onTap: () => AyahSharing.shareText(verse),
      ),
      _Action(
        icon: Icons.image_outlined,
        labelKey: 'share_image',
        onTap: _shareImage,
      ),
      _Action(
        icon: Icons.videocam_outlined,
        labelKey: 'video_studio',
        onTap: () {
          Navigator.of(context).pop();
          AyahVideoStudioPage.open(
            context,
            surahNumber: verse.surahNumber,
            fromVerse: verse.hafsVerseNumber,
          );
        },
      ),
    ];

    return Directionality(
      textDirection: context.appTextDirection,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppCard(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.md,
              ),
              child: Text(
                verse.text,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                textDirection: TextDirection.rtl,
                style: TextStyle(
                  fontFamily: settings.font.family,
                  fontSize: settings.fontSize * 0.7,
                  height: 1.9,
                  color: tokens.ink,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            // The one action most people came for sits above the grid, full
            // width, so the nine below are a clean 3 x 3 with no orphan row.
            AppGlassButton(
              expand: true,
              style: AppButtonStyle.primary,
              icon: Icons.play_arrow_rounded,
              label: context.tr('play_from_here'),
              onPressed: () {
                Navigator.of(context).pop();
                widget.onPlayFromHere();
              },
            ),
            const SizedBox(height: AppSpacing.md),
            LayoutBuilder(
              builder: (context, constraints) {
                const gap = AppSpacing.sm + 2;
                final width = (constraints.maxWidth - gap * 2) / 3;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final action in actions)
                      SizedBox(
                        width: width,
                        child: _ActionTile(action: action),
                      ),
                  ],
                );
              },
            ),
            if (isBookmarked) ...[
              const SizedBox(height: AppSpacing.lg),
              Padding(
                padding: const EdgeInsetsDirectional.only(
                  start: AppSpacing.xs,
                  bottom: AppSpacing.sm,
                ),
                child: Text(
                  context.tr('bookmark_tag'),
                  style: AppTextStyles.caption(
                    context,
                    fontSize: 12.5,
                    color: tokens.inkMuted,
                  ).copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final tag in BookmarkTag.values)
                    AppChip(
                      selected: _bookmark?.tag == tag,
                      onChanged: (_) => _setTag(tag),
                      label: context.tr('bookmark_tag_${tag.name}'),
                    ),
                ],
              ),
              if ((_bookmark?.note ?? '').isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                AppCard(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.edit_note_rounded,
                        size: 20,
                        color: tokens.inkFaint,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          _bookmark!.note,
                          style: AppTextStyles.body(
                            context,
                            fontSize: 14,
                            color: tokens.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _Action {
  const _Action({
    required this.icon,
    required this.labelKey,
    required this.onTap,
    this.tone = AppIconTone.brand,
    this.selected = false,
  });

  final IconData icon;
  final String labelKey;
  final VoidCallback? onTap;
  final AppIconTone tone;
  final bool selected;
}

/// One thing to do with a verse: a tinted glyph over its name, on a flat card.
class _ActionTile extends StatelessWidget {
  const _ActionTile({required this.action});

  final _Action action;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Opacity(
      opacity: action.onTap == null ? 0.5 : 1,
      child: AppCard(
        radius: AppRadii.md,
        padding: const EdgeInsets.symmetric(
          vertical: AppSpacing.md,
          horizontal: AppSpacing.xs,
        ),
        onTap:
            action.onTap == null
                ? null
                : () {
                  HapticFeedback.selectionClick();
                  action.onTap!();
                },
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: 88,
            minWidth: double.infinity,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              AppIconTile(
                action.icon,
                role: AppIconRole.row,
                tone: action.tone,
                selected: action.selected,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                context.tr(action.labelKey),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.caption(
                  context,
                  fontSize: 12,
                  color: tokens.ink,
                ).copyWith(fontWeight: FontWeight.w600, height: 1.3),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
