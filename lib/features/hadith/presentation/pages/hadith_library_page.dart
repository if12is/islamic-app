import 'dart:async';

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
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/app_section.dart';
import '../../../../core/widgets/custom_loader.dart';
import '../../domain/hadith.dart';
import '../providers/hadith_providers.dart';
import '../widgets/hadith_row.dart';

/// Topics, search and the saved shelf.
class HadithLibraryPage extends ConsumerStatefulWidget {
  const HadithLibraryPage({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => const HadithLibraryPage()),
  );

  @override
  ConsumerState<HadithLibraryPage> createState() => _HadithLibraryPageState();
}

class _HadithLibraryPageState extends ConsumerState<HadithLibraryPage> {
  final TextEditingController _query = TextEditingController();
  Timer? _debounce;

  /// Null until a search has answered for what is in the field.
  List<int>? _results;

  bool get _searching => _query.text.trim().length >= 2;

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _changed(String value) {
    _debounce?.cancel();
    setState(() => _results = null);
    if (!_searching) {
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 250), () async {
      final found = await ref.read(hadithRepositoryProvider).search(value);
      // A slower, older search must not overwrite a newer one.
      if (mounted && value == _query.text) {
        setState(() => _results = found.getOrElse(() => const []));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final index = ref.watch(hadithIndexProvider);
    return AppScaffold(
      title: 'hadith_library',
      showBack: true,
      body: index.when(
        loading: () => const Center(child: CustomLoader()),
        error: (_, _) => const HadithLoadError(),
        data: (index) => _body(context, index),
      ),
    );
  }

  Widget _body(BuildContext context, HadithIndex index) {
    final lang = Localizations.localeOf(context).languageCode;
    final results = _results;
    final saved = ref.watch(hadithFavouritesProvider);

    final head = <Widget>[
      AppTextField(
        controller: _query,
        hintText: context.tr('hadith_search_hint'),
        prefixIcon: Icons.search_rounded,
        textInputAction: TextInputAction.search,
        onChanged: _changed,
      ),
      const SizedBox(height: AppSpacing.md),
    ];

    if (_searching) {
      if (results == null) {
        head.add(const Center(child: CustomLoader()));
      } else {
        head.add(
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Text(
              results.isEmpty
                  ? context.tr('hadith_no_results')
                  : hadithCount(context, results.length),
              textAlign: TextAlign.center,
              style: AppTextStyles.caption(context),
            ),
          ),
        );
      }
    } else {
      head.addAll([
        HadithTopicRow(
          icon: Icons.bookmark_outline_rounded,
          title: context.tr('hadith_favourites'),
          count: saved.length,
          onTap:
              () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const HadithFavouritesPage(),
                ),
              ),
        ),
        SectionHeader(title: context.tr('hadith_topics')),
        for (final topic in index.childrenOf(0))
          HadithTopicRow(
            icon: Icons.menu_book_outlined,
            title: topic.title(lang),
            count: index.inTopic(topic.id).length,
            onTap: () => HadithTopicPage.open(context, topic),
          ),
        const HadithSourceLine(),
      ]);
    }

    final found = _searching ? results ?? const <int>[] : const <int>[];
    return ListView.builder(
      padding: AppScaffold.scrollPaddingOf(context),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      itemCount: head.length + found.length,
      itemBuilder:
          (context, i) =>
              i < head.length
                  ? head[i]
                  : HadithRow(summary: index.byId[found[i - head.length]]!),
    );
  }
}

/// A topic: its sub-topics, then every hadith under it.
class HadithTopicPage extends ConsumerWidget {
  const HadithTopicPage({super.key, required this.topic});

  final HadithTopic topic;

  static Future<void> open(BuildContext context, HadithTopic topic) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => HadithTopicPage(topic: topic),
        ),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = Localizations.localeOf(context).languageCode;
    final index = ref.watch(hadithIndexProvider).value;
    if (index == null) {
      return const AppScaffold(
        showBack: true,
        body: Center(child: CustomLoader()),
      );
    }
    final children = index.childrenOf(topic.id);
    final hadiths = index.inTopic(topic.id);
    final head = <Widget>[
      // In the body, where a long topic name can wrap.
      Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.xs),
        child: Text(
          topic.title(lang),
          textAlign: TextAlign.center,
          style: AppTextStyles.display(context, fontSize: 20),
        ),
      ),
      Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.md),
        child: Text(
          hadithCount(context, hadiths.length),
          textAlign: TextAlign.center,
          style: AppTextStyles.caption(context),
        ),
      ),
      for (final child in children)
        HadithTopicRow(
          icon: Icons.folder_open_rounded,
          title: child.title(lang),
          count: index.inTopic(child.id).length,
          onTap: () => HadithTopicPage.open(context, child),
        ),
      if (children.isNotEmpty) const SizedBox(height: AppSpacing.md),
    ];

    return AppScaffold(
      title: 'hadith_library',
      showBack: true,
      body: Builder(
        builder:
            (context) => ListView.builder(
              padding: AppScaffold.scrollPaddingOf(context),
              itemCount: head.length + hadiths.length,
              itemBuilder:
                  (context, i) =>
                      i < head.length
                          ? head[i]
                          : HadithRow(summary: hadiths[i - head.length]),
            ),
      ),
    );
  }
}

/// The saved shelf, newest first.
class HadithFavouritesPage extends ConsumerWidget {
  const HadithFavouritesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final index = ref.watch(hadithIndexProvider).value;
    final saved = [
      for (final id in ref.watch(hadithFavouritesProvider))
        if (index?.byId[id] case final summary?) summary,
    ];

    return AppScaffold(
      title: 'hadith_favourites',
      showBack: true,
      body:
          saved.isEmpty
              ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Text(
                    context.tr('hadith_favourites_empty'),
                    textAlign: TextAlign.center,
                    style: AppTextStyles.body(context),
                  ),
                ),
              )
              : Builder(
                builder:
                    (context) => ListView.builder(
                      padding: AppScaffold.scrollPaddingOf(context),
                      itemCount: saved.length,
                      itemBuilder:
                          (context, i) => HadithRow(summary: saved[i]),
                    ),
              ),
    );
  }
}

String hadithCount(BuildContext context, int n) => context
    .tr('hadith_count')
    .replaceAll('{n}', localizeDigits(context, '$n'));

class HadithTopicRow extends StatelessWidget {
  const HadithTopicRow({
    super.key,
    required this.icon,
    required this.title,
    required this.count,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: AppCard(
        onTap: onTap,
        padding: const EdgeInsets.all(AppSpacing.md),
        child: MergeSemantics(
          child: Row(
            children: [
              AppIconTile(icon, role: AppIconRole.row),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTextStyles.display(
                        context,
                        fontSize: 15.5,
                        color: tokens.ink,
                      ),
                    ),
                    Text(
                      hadithCount(context, count),
                      style: AppTextStyles.caption(
                        context,
                        color: tokens.inkFaint,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 22,
                color: tokens.inkFaint,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class HadithSourceLine extends StatelessWidget {
  const HadithSourceLine({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.lg),
    child: Text(
      '${context.tr('hadith_source')}: $kHadithSource',
      textAlign: TextAlign.center,
      style: AppTextStyles.caption(context, color: context.tokens.inkFaint),
    ),
  );
}

class HadithLoadError extends ConsumerWidget {
  const HadithLoadError({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Center(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            context.tr('hadith_load_error'),
            textAlign: TextAlign.center,
            style: AppTextStyles.body(context),
          ),
          const SizedBox(height: AppSpacing.md),
          AppGlassButton(
            label: context.tr('retry'),
            icon: Icons.refresh_rounded,
            onPressed: () {
              ref.invalidate(hadithIndexProvider);
              ref.invalidate(hadithProvider);
            },
          ),
        ],
      ),
    ),
  );
}
