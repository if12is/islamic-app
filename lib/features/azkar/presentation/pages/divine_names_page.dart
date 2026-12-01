import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/app_overlays.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/glass_container.dart';
import '../../domain/divine_names.dart';
import '../widgets/azkar_empty_state.dart';
import '../widgets/azkar_motion.dart';

/// The ninety-nine names, to read through or to search.
///
/// It opens on the hadith the count rests on, and says plainly that the listing
/// of the names is a narrator's and not part of the agreed-upon text. An app
/// that prints the list as if it were revelation teaches something false about
/// where it came from.
class DivineNamesPage extends StatefulWidget {
  const DivineNamesPage({super.key});

  @override
  State<DivineNamesPage> createState() => _DivineNamesPageState();
}

class _DivineNamesPageState extends State<DivineNamesPage> {
  final TextEditingController _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final results = DivineNames.search(_search.text);
    final language = Localizations.localeOf(context).languageCode;

    return AppScaffold(
      showBack: true,
      titleWidget: Text(
        context.tr('divine_names'),
        style: AppTextStyles.display(context, fontSize: 18, color: tokens.ink),
      ),
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: AppScaffold.scrollPaddingOf(context).copyWith(bottom: 0),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                StaggerIn(index: 0, child: _hadithCard(context, tokens)),
                const SizedBox(height: AppSpacing.md),
                StaggerIn(
                  index: 1,
                  child: GlassSearchField(
                    controller: _search,
                    hintText: context.tr('divine_names_search_hint'),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.sm,
                    AppSpacing.md,
                    AppSpacing.sm,
                    AppSpacing.sm,
                  ),
                  child: Text(
                    _search.text.trim().isEmpty
                        ? context.tr('azkar_tap_to_copy')
                        : AppLocalizations.translate(
                          language,
                          'azkar_names_shown',
                          replacements: {
                            'n': localizeDigits(context, '${results.length}'),
                          },
                        ),
                    style: AppTextStyles.caption(
                      context,
                      color: tokens.inkMuted,
                    ),
                  ),
                ),
              ]),
            ),
          ),
          if (results.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xl),
                child: AzkarEmptyState(message: context.tr('no_results')),
              ),
            )
          else
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                AppScaffold.scrollPaddingOf(context).left,
                0,
                AppScaffold.scrollPaddingOf(context).right,
                AppScaffold.scrollPaddingOf(context).bottom,
              ),
              sliver: SliverList.separated(
                itemCount: results.length,
                separatorBuilder:
                    (_, _) => const SizedBox(height: AppSpacing.sm),
                itemBuilder:
                    (context, index) => StaggerIn(
                      index: index + 2,
                      step: 35,
                      child: _NameCard(name: results[index]),
                    ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _hadithCard(BuildContext context, AppTokens tokens) {
    return AppCard(
      corners: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            DivineNames.hadithAr,
            textAlign: TextAlign.center,
            textDirection: TextDirection.rtl,
            style: AppTextStyles.quran(context, fontSize: 20),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            DivineNames.hadithSourceAr,
            textAlign: TextAlign.center,
            style: AppTextStyles.caption(
              context,
              fontSize: 12,
              color: tokens.goldInk,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: tokens.ink.withValues(alpha: 0.05),
              borderRadius: AppRadii.mdAll,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(
                    Icons.info_outline_rounded,
                    size: 17,
                    color: tokens.inkMuted,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    DivineNames.listingNoteAr,
                    style: AppTextStyles.caption(
                      context,
                      fontSize: 12,
                      color: tokens.inkMuted,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One name: its place in the list, the name itself large, what it means.
/// Tapping copies it, and the copy glyph turns into a tick to say so.
class _NameCard extends StatefulWidget {
  const _NameCard({required this.name});

  final DivineName name;

  @override
  State<_NameCard> createState() => _NameCardState();
}

class _NameCardState extends State<_NameCard> {
  bool _copied = false;
  Timer? _reset;

  @override
  void dispose() {
    _reset?.cancel();
    super.dispose();
  }

  Future<void> _copy() async {
    final name = widget.name;
    HapticFeedback.selectionClick();
    await Clipboard.setData(
      ClipboardData(text: '${name.arabic} — ${name.meaningAr}'),
    );
    if (!mounted) {
      return;
    }
    setState(() => _copied = true);
    _reset?.cancel();
    _reset = Timer(const Duration(milliseconds: 1400), () {
      if (mounted) {
        setState(() => _copied = false);
      }
    });
    AppToast.show(
      context,
      context.tr('copied'),
      type: AppToastType.success,
      duration: const Duration(seconds: 2),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final name = widget.name;

    return SpringPress(
      pressedScale: 0.98,
      child: AppCard(
        onTap: _copy,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // The number is a place in the list, not a rank — kept quiet.
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: tokens.gold.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(40 / 3),
              ),
              child: Text(
                localizeDigits(context, '${name.number}'),
                style: AppTextStyles.display(
                  context,
                  fontSize: 14,
                  color: tokens.goldInk,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name.arabic,
                    textDirection: TextDirection.rtl,
                    style: AppTextStyles.display(
                      context,
                      fontSize: 26,
                      color: tokens.brand,
                    ),
                  ),
                  Text(
                    name.transliteration,
                    style: AppTextStyles.caption(
                      context,
                      fontSize: 12,
                      color: tokens.inkFaint,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    name.meaningAr,
                    textDirection: TextDirection.rtl,
                    style: AppTextStyles.body(
                      context,
                      fontSize: 14,
                      color: tokens.ink,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            SizedBox(
              width: 32,
              height: 32,
              child: AnimatedSwitcher(
                duration: AppMotion.fast,
                child: Icon(
                  _copied ? Icons.check_rounded : Icons.copy_rounded,
                  key: ValueKey(_copied),
                  size: 18,
                  color: _copied ? tokens.brand : tokens.inkFaint,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
