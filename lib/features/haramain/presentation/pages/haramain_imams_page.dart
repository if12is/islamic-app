import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/app_logger.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon_tile.dart';
import '../../../../core/widgets/app_overlays.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/photo_card_background.dart';
import '../../../../core/widgets/app_section.dart';
import '../../../settings/presentation/widgets/staggered_entrance.dart';
import '../../domain/haramain_roster.dart';
import '../../domain/haramain_week.dart';
import '../providers/haramain_provider.dart';

/// Who leads each of the five prayers this week at the two Holy Mosques.
///
/// One imam per prayer for the whole week — that is what is announced, so
/// that is all the page claims. Muezzins are not published anywhere the app
/// can read, and are not mentioned.
class HaramainImamsPage extends ConsumerWidget {
  const HaramainImamsPage({super.key});

  static Future<void> open(BuildContext context) {
    return Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const HaramainImamsPage()));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.tokens;
    final state = ref.watch(haramainProvider);
    final week = state.week;

    return AppScaffold(
      title: 'haramain_title',
      showBack: true,
      body: Column(
        children: [
          // A thin bar rather than a spinner, so the cached week stays
          // readable while the refresh runs behind it.
          if (state.loading && week != null)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: AppSpacing.page),
              child: AppProgress.linear(height: 3, minWidth: 100),
            ),
          Expanded(
            child:
                week != null
                    ? _WeekView(week: week)
                    : state.loading
                    ? const Center(child: AppProgress.circular(size: 30))
                    : _Unavailable(
                      onRetry:
                          () => ref.read(haramainProvider.notifier).retry(),
                      tokens: tokens,
                    ),
          ),
        ],
      ),
    );
  }
}

class _Unavailable extends StatelessWidget {
  const _Unavailable({required this.onRetry, required this.tokens});

  final VoidCallback onRetry;
  final AppTokens tokens;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AppIconTile(
              Icons.cloud_off_rounded,
              role: AppIconRole.feature,
              tone: AppIconTone.neutral,
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              context.tr('haramain_unavailable'),
              textAlign: TextAlign.center,
              style: AppTextStyles.body(context, color: tokens.inkMuted),
            ),
            const SizedBox(height: AppSpacing.xl),
            AppGlassButton(
              label: context.tr('retry'),
              icon: Icons.refresh_rounded,
              style: AppButtonStyle.primary,
              onPressed: onRetry,
            ),
          ],
        ),
      ),
    );
  }
}

class _WeekView extends StatelessWidget {
  const _WeekView({required this.week});

  final HaramainWeek week;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final language = Localizations.localeOf(context).languageCode;
    final range = AppLocalizations.translate(
      language,
      'haramain_week_range',
      replacements: {
        'from': week.startHijri,
        'to': week.endHijri,
        'year': '${week.hijriYear}',
      },
    );
    final stale = week.hasEndedAt(DateTime.now());

    final children = <Widget>[
      // The one gold surface on the page: whose week this is.
      HeroCard(
        label: context.tr('haramain_each_prayer'),
        title: localizeDigits(context, range),
        ornament: HeroOrnament.mosque,
        photo: CardPhoto.haramain,
        height: 120,
      ),
      if (stale)
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.md),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: HintPill(
              text: context.tr('haramain_stale'),
              icon: Icons.history_rounded,
              tone: HintTone.accent,
            ),
          ),
        ),
      const SizedBox(height: AppSpacing.xl),
      for (final mosque in HaramainMosque.values)
        _MosqueCard(
          title: context.tr(
            mosque == HaramainMosque.haram
                ? 'haramain_haram'
                : 'haramain_nabawi',
          ),
          entries: week.of(mosque),
        ),
      Text(
        AppLocalizations.translate(
          language,
          'haramain_updated',
          replacements: {
            'time': localizeDigits(context, _stamp(week.fetchedAt)),
          },
        ),
        style: AppTextStyles.caption(context, color: tokens.inkFaint),
      ),
      _SourceLink(url: week.sourceUrl),
    ];

    return SingleChildScrollView(
      padding: AppScaffold.scrollPaddingOf(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++)
            StaggeredEntrance(index: i, child: children[i]),
        ],
      ),
    );
  }

  /// «11/10 21:45» in the phone's own clock. Written by hand rather than with
  /// intl's date formats, which need the locale's data loaded first.
  static String _stamp(DateTime when) {
    final local = when.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${local.day}/${local.month} ${two(local.hour)}:${two(local.minute)}';
  }
}

class _MosqueCard extends StatelessWidget {
  const _MosqueCard({required this.title, required this.entries});

  final String title;
  final Map<HaramainPrayer, ImamEntry> entries;

  static const Map<HaramainPrayer, (String, IconData)> _prayers = {
    HaramainPrayer.fajr: ('fajr', Icons.wb_twilight_rounded),
    HaramainPrayer.dhuhr: ('dhuhr', Icons.wb_sunny_rounded),
    HaramainPrayer.asr: ('asr', Icons.wb_cloudy_rounded),
    HaramainPrayer.maghrib: ('maghrib', Icons.nights_stay_rounded),
    HaramainPrayer.isha: ('isha', Icons.bedtime_rounded),
  };

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final english = Localizations.localeOf(context).languageCode != 'ar';

    return AppSettingsSection(
      header: title,
      children: [
        for (final prayer in HaramainPrayer.values)
          if (entries[prayer] case final entry?)
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.md,
              ),
              child: Row(
                children: [
                  AppIconTile(_prayers[prayer]!.$2, role: AppIconRole.row),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    flex: 2,
                    child: Text(
                      context.tr(_prayers[prayer]!.$1),
                      style: AppTextStyles.body(
                        context,
                        fontSize: 15,
                        color: tokens.inkMuted,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: Text(
                      _nameFor(entry, english),
                      style: AppTextStyles.display(
                        context,
                        fontSize: 18,
                        color: tokens.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
      ],
    );
  }

  static String _nameFor(ImamEntry entry, bool english) {
    if (english) {
      final imam = haramainImamById(entry.rosterId);
      if (imam != null) {
        return imam.nameEn;
      }
    }
    return entry.displayName;
  }
}

class _SourceLink extends StatelessWidget {
  const _SourceLink({required this.url});

  final String url;

  /// The source is named after the host the week came from; a week stored
  /// before Shahd Now was added has an Al-Madina link and keeps its name.
  static String _sourceKey(String url) {
    final host = Uri.tryParse(url)?.host ?? '';
    return host.endsWith('shahdnow.sa')
        ? 'haramain_source_shahd'
        : 'haramain_source';
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: AppGlassButton(
        label: context.tr(_sourceKey(url)),
        icon: Icons.open_in_new_rounded,
        style: AppButtonStyle.quiet,
        onPressed: () => _open(context),
      ),
    );
  }

  Future<void> _open(BuildContext context) async {
    final failed = context.tr('haramain_open_failed');
    try {
      final launched = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
      if (!launched && context.mounted) {
        AppToast.show(context, failed, type: AppToastType.error);
      }
    } on Object catch (error, stackTrace) {
      AppLogger.error('Failed to open the imams article', error, stackTrace);
      if (context.mounted) {
        AppToast.show(context, failed, type: AppToastType.error);
      }
    }
  }
}
