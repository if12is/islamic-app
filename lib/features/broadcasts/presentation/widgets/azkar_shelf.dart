import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/app_icon_tile.dart';
import '../../../../core/widgets/app_overlays.dart';
import '../../../../core/widgets/app_section.dart';
import '../../../azkar/domain/azkar_share_copy.dart' show AzkarSharePeriod;
import '../../data/recordings_catalogue.dart';
import '../../domain/recording.dart';
import '../pages/recording_collection_page.dart';
import '../providers/recordings_provider.dart';

/// Say when a recording could not be played. Only the route on screen speaks,
/// so a page pushed over another does not produce the message twice.
void listenForRecordingErrors(BuildContext context, WidgetRef ref) {
  ref.listen<RecordingsState>(recordingsProvider, (previous, next) {
    final key = next.errorKey;
    if (key == null ||
        key == previous?.errorKey ||
        ModalRoute.of(context)?.isCurrent == false) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!context.mounted) {
        return;
      }
      AppToast.show(context, context.tr(key), type: AppToastType.warning);
      ref.read(recordingsProvider.notifier).clearError();
    });
  });
}

String _periodKey(AzkarSharePeriod period) =>
    period == AzkarSharePeriod.morning
        ? 'azkar_audio_morning'
        : 'azkar_audio_evening';

/// The morning and the evening adhkar, each under its own heading, one row a
/// reader. A tap plays; a tap on the one playing pauses it.
class AzkarShelf extends ConsumerWidget {
  const AzkarShelf({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final period in AzkarSharePeriod.values) ...[
          if (period != AzkarSharePeriod.values.first)
            const SizedBox(height: AppSpacing.md),
          SectionHeader(
            title: context.tr(_periodKey(period)),
            subtitle: context.tr('azkar_audio_by_readers'),
          ),
          for (final collection in RecordingsCatalogue.azkar(period))
            _AzkarRow(
              collection: collection,
              onTap: () => unawaited(_play(ref, collection)),
            ),
        ],
      ],
    );
  }
}

Future<void> _play(WidgetRef ref, RecordingCollection collection) async {
  final controller = ref.read(recordingsProvider.notifier);
  final tracks = await RecordingsCatalogue.tracks(collection);
  await controller.play(collection, tracks, 0);
}

/// The readers of one period, from the page where those adhkar are read.
/// Choosing one starts it and opens its player, where the seek bar is.
Future<void> showAzkarRecordings(
  BuildContext context,
  AzkarSharePeriod period,
) async {
  final chosen = await AppSheet.show<RecordingCollection>(
    context: context,
    title: context.tr(_periodKey(period)),
    builder:
        (sheetContext) => SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final collection in RecordingsCatalogue.azkar(period))
                _AzkarRow(
                  collection: collection,
                  onTap: () => Navigator.of(sheetContext).pop(collection),
                ),
            ],
          ),
        ),
  );
  if (chosen == null || !context.mounted) {
    return;
  }
  final container = ProviderScope.containerOf(context, listen: false);
  final playback = container.read(recordingsProvider);
  // Choosing the one already playing opens it, and does not pause it.
  if (playback.collection?.id != chosen.id || !playback.playing) {
    final controller = container.read(recordingsProvider.notifier);
    unawaited(
      RecordingsCatalogue.tracks(
        chosen,
      ).then((tracks) => controller.play(chosen, tracks, 0)),
    );
  }
  unawaited(RecordingCollectionPage.open(context, chosen));
}

class _AzkarRow extends ConsumerWidget {
  const _AzkarRow({required this.collection, required this.onTap});

  final RecordingCollection collection;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playback = ref.watch(recordingsProvider);
    final isCurrent = playback.collection?.id == collection.id;
    final playing = isCurrent && playback.playing;
    final length = collection.length!;
    final seconds = length.inSeconds.remainder(60).toString().padLeft(2, '0');

    return AppListRow(
      title: collection.reciterAr,
      meta: context.tr(_periodKey(collection.period!)),
      trailingText: localizeDigits(context, '${length.inMinutes}:$seconds'),
      selected: isCurrent,
      leading: AppIconTile(
        playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
        role: AppIconRole.row,
        tone: isCurrent ? AppIconTone.brand : AppIconTone.neutral,
        selected: isCurrent,
      ),
      onTap: onTap,
    );
  }
}
