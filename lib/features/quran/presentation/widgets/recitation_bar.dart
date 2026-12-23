import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_section.dart';
import '../../data/services/audio_download_service.dart';
import '../../data/services/tilawa_store.dart';
import '../controllers/recitation_session.dart';
import 'tilawa_cards.dart';
import 'tilawa_summary_card.dart';

/// How much of the surah to recite, from the chosen verse on.
enum RecitationScope { verse, page, surah }

/// The recitation controls, in the place of the reader's toolbar.
///
/// The Mushaf stays on the screen; everything else a recitation needs — the
/// one-time download, the microphone, what to look at again at the end — comes
/// up from here instead of on a page of its own.
class RecitationBar extends StatelessWidget {
  const RecitationBar({
    super.key,
    required this.session,
    required this.concealed,
    required this.onConceal,
    required this.scope,
    required this.onScope,
    required this.onClose,
  });

  final RecitationSession session;
  final bool concealed;
  final ValueChanged<bool> onConceal;

  /// Null when the passage was given (a memorisation item) and is not to be
  /// widened.
  final RecitationScope? scope;
  final ValueChanged<RecitationScope> onScope;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return ListenableBuilder(
      listenable: session,
      builder:
          (context, _) => ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 520,
              maxHeight: MediaQuery.sizeOf(context).height * 0.62,
            ),
            // Solid: it holds text, and it lies over the page's own.
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: tokens.surfaceRaised,
                borderRadius: AppRadii.lgAll,
                border: Border.all(color: tokens.line),
                boxShadow: AppShadows.lift(tokens.ink),
              ),
              child: Material(
                type: MaterialType.transparency,
                // The glass header listens for scrolling to know whether text
                // is behind it. This little scroll view changing height told it
                // the page was at its top, and the header lost its frost.
                child: NotificationListener<Notification>(
                  onNotification:
                      (n) =>
                          n is ScrollNotification ||
                          n is ScrollMetricsNotification,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: AnimatedSize(
                      duration:
                          MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : AppMotion.fast,
                      alignment: Alignment.bottomCenter,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: _content(context),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
    );
  }

  List<Widget> _content(BuildContext context) {
    final summary = session.summary;
    final phase = session.phase;
    String size(TilawaTier tier) =>
        AudioDownloadService.formatBytes(session.bytesFor(tier));

    return [
      if (session.errorKey case final key?)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: TilawaErrorCard(
            messageKey: key,
            detail: session.errorDetail,
            onRetry:
                session.canRetry ? () => unawaited(session.retryLoad()) : null,
          ),
        ),
      if (session.suggestsLite)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: TilawaLiteHint(
            onSwitch: () => unawaited(session.switchToLite()),
            onDismiss: session.dismissLiteHint,
          ),
        ),
      if (phase == RecitationPhase.needsDownload ||
          phase == RecitationPhase.downloading) ...[
        TilawaDownloadCard(
          downloading: phase == RecitationPhase.downloading,
          fraction: session.downloadFraction,
          fullSize: size(TilawaTier.full),
          liteSize: size(TilawaTier.lite),
          onFull: () => session.startDownload(TilawaTier.full),
          onLite: () => session.startDownload(TilawaTier.lite),
          onCancel: session.cancelDownload,
        ),
        const SizedBox(height: AppSpacing.sm),
        _close(context),
      ] else ...[
        if (summary != null && !session.isListening)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: TilawaSummaryCard(
              summary: summary,
              mistakes: session.mistakes ?? const [],
              concealed: concealed,
              onAgain: () => unawaited(session.start()),
              onToggleText: () => onConceal(!concealed),
            ),
          ),
        if (summary == null &&
            scope != null &&
            phase != RecitationPhase.failed &&
            !session.isListening) ...[
          Center(
            child: PillSelector<RecitationScope>(
              compact: true,
              scrollable: false,
              value: scope!,
              onChanged: onScope,
              options: [
                for (final value in RecitationScope.values)
                  PillOption(
                    value: value,
                    label: context.tr('recite_scope_${value.name}'),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        _controls(context),
      ],
    ];
  }

  Widget _close(BuildContext context) => AppGlassButton(
    style: AppButtonStyle.quiet,
    label: context.tr('recite_close'),
    onPressed: onClose,
  );

  Widget _controls(BuildContext context) {
    final tokens = context.tokens;
    final phase = session.phase;
    final listening = session.isListening;
    final ready = phase == RecitationPhase.ready || listening;

    return Row(
      children: [
        AppIconButton(
          icon: Icons.close_rounded,
          tooltip: context.tr('recite_close'),
          flat: true,
          onPressed: onClose,
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(child: _status(context)),
        const SizedBox(width: AppSpacing.sm),
        AppIconButton(
          icon:
              concealed
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
          tooltip: context.tr(
            concealed ? 'recite_x_show_text' : 'recite_x_hide_text',
          ),
          flat: true,
          onPressed: () => onConceal(!concealed),
        ),
        if (listening && concealed)
          AppIconButton(
            icon: Icons.lightbulb_outline_rounded,
            tooltip: context.tr('recite_peek'),
            color: tokens.goldInk,
            flat: true,
            onPressed: session.peekNext,
          ),
        const SizedBox(width: AppSpacing.xs),
        _Mic(session: session, enabled: ready),
      ],
    );
  }

  Widget _status(BuildContext context) {
    final tokens = context.tokens;
    final progress = session.progress;
    final loading =
        session.phase == RecitationPhase.checking ||
        session.phase == RecitationPhase.loading;
    final title = context.tr(
      loading
          ? 'recite_loading'
          : session.isListening
          ? (progress != null && progress.furthestHeard < 0
              ? 'recite_finding'
              : 'recite_listening')
          : session.phase == RecitationPhase.failed
          ? 'recite_title'
          : 'recite_x_start_hint',
    );
    return Semantics(
      liveRegion: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.body(
              context,
              fontSize: 14,
              height: 1.45,
              fontWeight: FontWeight.w600,
              color: tokens.ink,
            ),
          ),
          if (loading)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: LayoutBuilder(
                builder:
                    (_, constraints) => AppProgress.linear(
                      value:
                          session.loadFraction > 0
                              ? session.loadFraction
                              : null,
                      height: 4,
                      minWidth: constraints.maxWidth,
                    ),
              ),
            )
          else if (session.isListening && progress != null)
            Text(
              localizeDigits(
                context,
                context
                    .tr('recite_words_of')
                    .replaceAll('{n}', '${progress.heardCount}')
                    .replaceAll('{total}', '${progress.length}'),
              ),
              style: AppTextStyles.caption(
                context,
                fontSize: 12,
                height: 1.4,
                color: tokens.inkMuted,
              ),
            ),
        ],
      ),
    );
  }
}

/// The microphone: a filled circle whose ring follows the voice.
///
/// Drawn from the ten-a-second level reports and nothing faster. The phone is
/// running a speech model at the same time; an animation at the full frame
/// rate is time taken from it.
class _Mic extends StatelessWidget {
  const _Mic({required this.session, required this.enabled});

  final RecitationSession session;
  final bool enabled;

  static const double _size = 56;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final listening = session.isListening;
    final colour = listening ? tokens.danger : tokens.brand;
    final glyph = tokens.isDark ? tokens.ground : tokens.surfaceRaised;
    return Semantics(
      button: true,
      enabled: enabled,
      label: context.tr(listening ? 'recite_stop' : 'recite_start'),
      excludeSemantics: true,
      child: ValueListenableBuilder<RecitationLevel>(
        valueListenable: session.level,
        builder: (context, level, child) {
          final voice =
              listening ? ((level.db + 60) / 50).clamp(0.0, 1.0) : 0.0;
          return DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                if (listening)
                  BoxShadow(
                    color: colour.withValues(alpha: 0.28),
                    spreadRadius: 1 + voice * 9,
                  ),
              ],
            ),
            child: child,
          );
        },
        child: Material(
          color: enabled ? colour : tokens.line,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: enabled ? () => unawaited(session.toggle()) : null,
            child: SizedBox.square(
              dimension: _size,
              child: Icon(
                listening ? Icons.stop_rounded : Icons.mic_rounded,
                size: 28,
                color: enabled ? glyph : tokens.inkFaint,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
