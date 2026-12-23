import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/app_overlays.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/app_section.dart';
import '../../../../core/widgets/custom_loader.dart';
import '../../domain/hadith.dart';
import '../providers/hadith_providers.dart';
import '../widgets/hadith_text.dart';
import 'hadith_library_page.dart';
import 'hadith_share_page.dart';

/// One hadith: the text large, its grade and attribution, the explanation,
/// the benefits and the word meanings, all from HadeethEnc.com.
class HadithPage extends ConsumerWidget {
  const HadithPage({super.key, required this.id});

  final int id;

  static Future<void> open(BuildContext context, int id) => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => HadithPage(id: id)));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hadith = ref.watch(hadithProvider(id));
    return AppScaffold(
      title: 'hadith_title',
      showBack: true,
      body: hadith.when(
        loading: () => const Center(child: CustomLoader()),
        error: (_, _) => const HadithLoadError(),
        data: (hadith) => _HadithBody(hadith: hadith),
      ),
    );
  }
}

class _HadithBody extends ConsumerWidget {
  const _HadithBody({required this.hadith});

  final Hadith hadith;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = Localizations.localeOf(context).languageCode;
    final tokens = context.tokens;
    final summary = hadith.summary;
    final english = hadith.inEnglish(lang);
    final saved = ref.watch(hadithFavouritesProvider).contains(summary.id);
    final explanation = hadith.explanation(lang);
    // The benefits and meanings exist in Arabic only.
    final hints = english ? const <String>[] : hadith.hints;
    final words = english ? const <HadithWord>[] : hadith.words;

    Widget prose(String text, {bool ltr = false}) => Text(
      text,
      textDirection: ltr ? TextDirection.ltr : TextDirection.rtl,
      style: AppTextStyles.body(context, fontSize: 15.5, color: tokens.ink),
    );

    Widget section(String key, Widget child) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpacing.lg),
        SectionHeader(title: context.tr(key)),
        AppCard(child: child),
      ],
    );

    return Builder(
      builder:
          (context) => ListView(
            padding: AppScaffold.scrollPaddingOf(context),
            children: [
              AppCard(
                corners: true,
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    HadithText(hadith, fontSize: 26, color: tokens.ink),
                    const SizedBox(height: AppSpacing.md),
                    Divider(color: tokens.line),
                    Text(
                      '${summary.attribution(lang)} · ${summary.grade(lang)}',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.caption(
                        context,
                        fontSize: 13.5,
                        color: tokens.inkMuted,
                      ),
                    ),
                    Text(
                      kHadithSource,
                      textAlign: TextAlign.center,
                      style: AppTextStyles.caption(
                        context,
                        color: tokens.inkFaint,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  AppGlassButton(
                    label: context.tr(saved ? 'hadith_saved' : 'hadith_save'),
                    icon:
                        saved
                            ? Icons.bookmark_rounded
                            : Icons.bookmark_outline_rounded,
                    onPressed:
                        () => ref
                            .read(hadithFavouritesProvider.notifier)
                            .toggle(summary.id),
                  ),
                  AppGlassButton(
                    label: context.tr('copy'),
                    icon: Icons.copy_rounded,
                    onPressed: () async {
                      await Clipboard.setData(
                        ClipboardData(text: hadith.shareText(lang)),
                      );
                      if (context.mounted) {
                        AppToast.show(
                          context,
                          context.tr('hadith_copied'),
                          type: AppToastType.success,
                        );
                      }
                    },
                  ),
                  AppGlassButton(
                    label: context.tr('hadith_share_text'),
                    icon: Icons.ios_share_rounded,
                    onPressed:
                        () => SharePlus.instance.share(
                          ShareParams(text: hadith.shareText(lang)),
                        ),
                  ),
                  if (hadith.fitsPicture)
                    AppGlassButton(
                      label: context.tr('hadith_share_image'),
                      icon: Icons.image_outlined,
                      onPressed: () => HadithSharePage.open(context, hadith),
                    ),
                ],
              ),
              if (explanation.isNotEmpty)
                section(
                  'hadith_explanation',
                  prose(explanation, ltr: english),
                ),
              if (hints.isNotEmpty)
                section(
                  'hadith_hints',
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final hint in hints)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                          child: Row(
                            textDirection: TextDirection.rtl,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(top: 11),
                                child: Icon(
                                  Icons.circle,
                                  size: 6,
                                  color: tokens.gold,
                                ),
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(child: prose(hint)),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              if (words.isNotEmpty)
                section(
                  'hadith_words',
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final word in words)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                          child: prose('${word.word}: ${word.meaning}'),
                        ),
                    ],
                  ),
                ),
              const HadithSourceLine(),
            ],
          ),
    );
  }
}
