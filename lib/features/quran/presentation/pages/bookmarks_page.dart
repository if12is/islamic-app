import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../data/bookmark_store.dart';
import '../providers/bookmarks_provider.dart';
import '../widgets/quran_reveal.dart';
import '../widgets/quran_states.dart';
import 'notes_page.dart';
import 'surah_reader_page.dart';

/// Everything the reader has saved: bookmarks, memorisation marks, and notes.
class BookmarksPage extends ConsumerStatefulWidget {
  const BookmarksPage({super.key});

  @override
  ConsumerState<BookmarksPage> createState() => _BookmarksPageState();
}

class _BookmarksPageState extends ConsumerState<BookmarksPage> {
  BookmarkTag? _filter;

  @override
  Widget build(BuildContext context) {
    final bookmarks = ref.watch(bookmarksProvider);

    return AppScaffold(
      showBack: true,
      title: 'bookmarks',
      actions: [
        AppIconButton(
          tooltip: context.tr('my_reflections'),
          icon: Icons.edit_note_rounded,
          onPressed:
              () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const NotesPage()),
              ),
        ),
      ],
      body: bookmarks.when(
        loading: () => const QuranLoading(),
        error: (error, _) => QuranErrorState(message: error.toString()),
        data: (items) {
          final filtered =
              _filter == null
                  ? items
                  : items.where((item) => item.tag == _filter).toList();

          return Builder(
            builder: (context) {
              final padding = AppScaffold.scrollPaddingOf(context);
              return Column(
                children: [
                  AppGlassGroup(
                    child: SizedBox(
                      height: 56,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        padding: EdgeInsets.fromLTRB(
                          padding.left,
                          AppSpacing.sm,
                          padding.right,
                          AppSpacing.sm,
                        ),
                        children: [
                          Center(
                            child: AppChip(
                              selected: _filter == null,
                              onChanged: (_) => setState(() => _filter = null),
                              label: context.tr('all'),
                            ),
                          ),
                          for (final tag in BookmarkTag.values) ...[
                            const SizedBox(width: AppSpacing.sm),
                            Center(
                              child: AppChip(
                                selected: _filter == tag,
                                onChanged: (_) => setState(() => _filter = tag),
                                label: context.tr('bookmark_tag_${tag.name}'),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  if (filtered.isEmpty)
                    Expanded(
                      child: QuranEmptyState(
                        icon: Icons.bookmark_border_rounded,
                        message: context.tr('bookmarks_empty_hint'),
                      ),
                    )
                  else
                    Expanded(
                      child: ListView.separated(
                        padding: padding.copyWith(top: AppSpacing.sm),
                        itemCount: filtered.length,
                        separatorBuilder:
                            (_, _) => const SizedBox(height: AppSpacing.md),
                        itemBuilder:
                            (context, index) => QuranReveal(
                              index: index,
                              child: _bookmarkTile(filtered[index]),
                            ),
                      ),
                    ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Widget _bookmarkTile(QuranBookmark bookmark) {
    final tokens = context.tokens;
    final tagColor = bookmarkTagColor(
      bookmark.tag,
      Theme.of(context).colorScheme,
    );

    return Dismissible(
      key: ValueKey(bookmark.key),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: AlignmentDirectional.centerEnd,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
        decoration: BoxDecoration(
          color: tokens.danger.withValues(alpha: 0.16),
          borderRadius: AppRadii.lgAll,
        ),
        child: Icon(Icons.delete_outline_rounded, color: tokens.danger),
      ),
      onDismissed: (_) {
        ref
            .read(bookmarksProvider.notifier)
            .remove(bookmark.surahNumber, bookmark.verseNumber);
      },
      child: AppCard(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        onTap:
            () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder:
                    (_) => SurahReaderPage(
                      surahNumber: bookmark.surahNumber,
                      initialVerse: bookmark.verseNumber,
                    ),
              ),
            ),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                width: 5,
                decoration: BoxDecoration(
                  color: tagColor,
                  borderRadius: AppRadii.pillAll,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${context.tr('surah_word')} ${bookmark.surahName} · '
                      '${context.tr('ayah_word')} '
                      '${localizeDigits(context, '${bookmark.verseNumber}')}',
                      style: AppTextStyles.display(
                        context,
                        fontSize: 16,
                        color: tokens.ink,
                      ),
                    ),
                    if (bookmark.preview.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        bookmark.preview,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textDirection: TextDirection.rtl,
                        style: TextStyle(
                          fontFamily: AppTextStyles.quranFamily,
                          fontSize: 17,
                          height: 1.8,
                          color: tokens.inkMuted,
                        ),
                      ),
                    ],
                    if (bookmark.note.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.sm),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.edit_note_rounded,
                              size: 18,
                              color: tokens.inkFaint,
                            ),
                            const SizedBox(width: AppSpacing.xs + 2),
                            Expanded(
                              child: Text(
                                bookmark.note,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.caption(
                                  context,
                                  fontSize: 13,
                                  color: tokens.inkMuted,
                                ),
                              ),
                            ),
                          ],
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
