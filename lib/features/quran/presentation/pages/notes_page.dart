import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_overlays.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/glass_container.dart';
import '../../data/bookmark_store.dart';
import '../../data/services/mushaf_reader.dart';
import '../../data/services/quran_local_service.dart';
import '../providers/bookmarks_provider.dart';
import '../widgets/quran_reveal.dart';
import '../widgets/quran_states.dart';
import 'surah_reader_page.dart';

/// Everything the reader has written down, in one place.
///
/// Notes live on bookmarks, so this screen is a filtered view of them — with
/// search, ordering, editing, and a plain-text export the user owns.
class NotesPage extends ConsumerStatefulWidget {
  const NotesPage({super.key});

  @override
  ConsumerState<NotesPage> createState() => _NotesPageState();
}

enum _NotesOrder { newest, mushaf }

class _NotesPageState extends ConsumerState<NotesPage> {
  final TextEditingController _searchController = TextEditingController();
  _NotesOrder _order = _NotesOrder.newest;
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<QuranBookmark> _visibleNotes(List<QuranBookmark> all) {
    final needle = QuranLocalService.normalizeArabic(_query);
    final notes =
        all.where((bookmark) {
          if (bookmark.note.trim().isEmpty) {
            return false;
          }
          if (needle.isEmpty) {
            return true;
          }
          return QuranLocalService.normalizeArabic(
                bookmark.note,
              ).contains(needle) ||
              QuranLocalService.normalizeArabic(
                bookmark.surahName,
              ).contains(needle) ||
              QuranLocalService.normalizeArabic(
                bookmark.preview,
              ).contains(needle);
        }).toList();

    if (_order == _NotesOrder.mushaf) {
      notes.sort((a, b) {
        final bySurah = a.surahNumber.compareTo(b.surahNumber);
        return bySurah != 0 ? bySurah : a.verseNumber.compareTo(b.verseNumber);
      });
    } else {
      notes.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    }

    return notes;
  }

  Future<void> _export(List<QuranBookmark> notes) async {
    if (notes.isEmpty) {
      return;
    }

    final buffer =
        StringBuffer()
          ..writeln('# ${context.tr('my_reflections')}')
          ..writeln();

    for (final note in notes) {
      // Bookmarks are stored in Hafs numbering whatever the reader reads, so
      // the export quotes the verse as the reading in force writes it while
      // still finding it by the number it was saved under.
      await MushafReader.warm(note.surahNumber);
      final verse = MushafReader.verseOf(note.surahNumber, note.verseNumber);
      final number = MushafReader.numberLabelOf(
        note.surahNumber,
        note.verseNumber,
      );
      buffer
        ..writeln('## ${note.surahName} — $number')
        ..writeln()
        ..writeln('> ${verse.text}')
        ..writeln()
        ..writeln(note.note)
        ..writeln()
        ..writeln('---')
        ..writeln();
    }

    await SharePlus.instance.share(ShareParams(text: buffer.toString()));
  }

  Future<void> _editNote(QuranBookmark bookmark) async {
    final controller = TextEditingController(text: bookmark.note);
    final saved = await AppDialog.show<bool>(
      context: context,
      title: context.tr('add_note'),
      content: AppTextField(
        controller: controller,
        maxLines: 5,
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
      await MushafReader.warm(bookmark.surahNumber);
      final verse = MushafReader.verseOf(
        bookmark.surahNumber,
        bookmark.verseNumber,
      );
      final text = controller.text.trim();
      await ref
          .read(bookmarksProvider.notifier)
          .save(
            verse: verse,
            tag: bookmark.tag,
            note: text.length > 500 ? text.substring(0, 500) : text,
          );
    }
    controller.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bookmarks = ref.watch(bookmarksProvider);
    final tokens = context.tokens;

    return AppScaffold(
      showBack: true,
      title: 'my_reflections',
      actions: [
        AppIconButton(
          tooltip: context.tr('sort'),
          icon: Icons.swap_vert_rounded,
          onPressed:
              () => setState(() {
                _order =
                    _order == _NotesOrder.newest
                        ? _NotesOrder.mushaf
                        : _NotesOrder.newest;
              }),
        ),
        AppIconButton(
          tooltip: context.tr('export_notes'),
          icon: Icons.ios_share_rounded,
          onPressed: () => _export(_visibleNotes(bookmarks.value ?? const [])),
        ),
      ],
      body: bookmarks.when(
        loading: () => const QuranLoading(),
        error: (error, _) => QuranErrorState(message: error.toString()),
        data: (all) {
          final notes = _visibleNotes(all);

          return Builder(
            builder: (context) {
              final padding = AppScaffold.scrollPaddingOf(context);
              return Column(
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      padding.left,
                      AppSpacing.sm,
                      padding.right,
                      AppSpacing.sm,
                    ),
                    child: GlassSearchField(
                      controller: _searchController,
                      hintText: context.tr('search_notes_hint'),
                      onChanged: (value) => setState(() => _query = value),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: padding.left + AppSpacing.xs,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.swap_vert_rounded,
                          size: 15,
                          color: tokens.inkFaint,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Text(
                          _order == _NotesOrder.newest
                              ? context.tr('sort_newest')
                              : context.tr('sort_mushaf'),
                          style: AppTextStyles.caption(
                            context,
                            color: tokens.inkFaint,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '${notes.length}',
                          style: AppTextStyles.caption(
                            context,
                            color: tokens.inkFaint,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (notes.isEmpty)
                    Expanded(
                      child: QuranEmptyState(
                        icon: Icons.edit_note_rounded,
                        message: context.tr('no_notes_yet'),
                      ),
                    )
                  else
                    Expanded(
                      child: ListView.separated(
                        padding: padding.copyWith(top: AppSpacing.md),
                        itemCount: notes.length,
                        separatorBuilder:
                            (_, _) => const SizedBox(height: AppSpacing.md),
                        itemBuilder:
                            (context, index) => QuranReveal(
                              index: index,
                              child: _noteCard(notes[index]),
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

  Widget _noteCard(QuranBookmark bookmark) {
    final tokens = context.tokens;
    final tagColor = bookmarkTagColor(
      bookmark.tag,
      Theme.of(context).colorScheme,
    );
    // AppCard: this was a bordered container at radius 16 with its own
    // padding, in an app whose cards are 28 with a soft shadow and no border.
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 6,
                height: 22,
                decoration: BoxDecoration(
                  color: tagColor,
                  borderRadius: AppRadii.pillAll,
                ),
              ),
              const SizedBox(width: AppSpacing.sm + 2),
              Expanded(
                child: Text(
                  '${context.tr('surah_word')} ${bookmark.surahName} · '
                  '${context.tr('ayah_word')} '
                  '${localizeDigits(context, '${bookmark.verseNumber}')}',
                  style: AppTextStyles.display(
                    context,
                    fontSize: 16,
                    color: tokens.ink,
                  ),
                ),
              ),
              AppIconButton(
                flat: true,
                tooltip: context.tr('add_note'),
                icon: Icons.edit_outlined,
                onPressed: () => _editNote(bookmark),
              ),
            ],
          ),
          if (bookmark.preview.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              bookmark.preview,
              textDirection: TextDirection.rtl,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: AppTextStyles.quranFamily,
                fontSize: 18,
                height: 1.9,
                color: tokens.inkMuted,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: tokens.brand.withValues(
                alpha: tokens.isDark ? 0.14 : 0.07,
              ),
              borderRadius: AppRadii.mdAll,
            ),
            child: Text(
              bookmark.note,
              style: AppTextStyles.body(
                context,
                fontSize: 14.5,
                height: 1.7,
                color: tokens.ink,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppGlassButton(
              style: AppButtonStyle.quiet,
              onPressed:
                  () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder:
                          (_) => SurahReaderPage(
                            surahNumber: bookmark.surahNumber,
                            initialVerse: bookmark.verseNumber,
                          ),
                    ),
                  ),
              icon: Icons.menu_book_rounded,
              label: context.tr('open_in_reader'),
            ),
          ),
        ],
      ),
    );
  }
}
