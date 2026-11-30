import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/app_logger.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon_tile.dart';
import '../../../../core/widgets/app_overlays.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/app_section.dart';
import '../../domain/broadcast.dart';
import '../providers/radio_provider.dart';

/// One television channel, playing while this page is open.
///
/// It stops on the way out rather than carrying on in the background: video
/// nobody is looking at is only a flat battery, and unlike the radio there is
/// nothing to listen to with the screen off.
class LiveTvPage extends ConsumerStatefulWidget {
  const LiveTvPage({super.key, required this.channel});

  final Broadcast channel;

  static Future<void> open(BuildContext context, Broadcast channel) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => LiveTvPage(channel: channel)),
    );
  }

  @override
  ConsumerState<LiveTvPage> createState() => _LiveTvPageState();
}

class _LiveTvPageState extends ConsumerState<LiveTvPage> {
  VideoPlayerController? _controller;
  String? _errorKey;
  String? _errorDetail;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    // A channel and a station at once is nobody's intention.
    ref.read(radioProvider.notifier).stop();
    _start();
  }

  @override
  void dispose() {
    WakelockPlus.disable();
    _controller?.dispose();
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    super.dispose();
  }

  Future<void> _start() async {
    setState(() {
      _loading = true;
      _errorKey = null;
      _errorDetail = null;
    });

    for (final source in widget.channel.sources) {
      final controller = VideoPlayerController.networkUrl(Uri.parse(source));
      try {
        await controller.initialize();
        if (!mounted) {
          await controller.dispose();
          return;
        }
        await controller.play();
        await WakelockPlus.enable();
        setState(() {
          _controller = controller;
          _loading = false;
        });
        return;
      } catch (e, stack) {
        await controller.dispose();
        AppLogger.warning('Channel source failed ($source): $e');
        if (source == widget.channel.sources.last) {
          AppLogger.error('Live TV failed', e, stack);
          if (mounted) {
            setState(() {
              _loading = false;
              _errorKey = 'broadcast_channel_down';
              _errorDetail = e.toString();
            });
          }
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final controller = _controller;

    return AppScaffold(
      showBack: true,
      titleWidget: Text(
        widget.channel.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTextStyles.display(context, fontSize: 17, color: tokens.ink),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.page),
          child: AnimatedSwitcher(
            duration: AppMotion.base,
            child:
                _loading
                    ? _connecting(tokens)
                    : controller != null
                    ? _player(tokens, controller)
                    : _failure(tokens),
          ),
        ),
      ),
    );
  }

  Widget _connecting(AppTokens tokens) {
    return Column(
      key: const ValueKey('connecting'),
      mainAxisSize: MainAxisSize.min,
      children: [
        const AppIconTile(Icons.live_tv_rounded, role: AppIconRole.feature),
        const SizedBox(height: AppSpacing.xl),
        const AppProgress.circular(size: 28),
        const SizedBox(height: AppSpacing.lg),
        Text(
          context.tr('broadcast_connecting'),
          style: AppTextStyles.caption(context, color: tokens.inkMuted),
        ),
      ],
    );
  }

  Widget _player(AppTokens tokens, VideoPlayerController controller) {
    return Column(
      key: const ValueKey('player'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // The screen: a dark rounded stage with a soft lift, so the picture
        // reads as an object on the page rather than a hole in it.
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: AppRadii.lgAll,
            boxShadow: AppShadows.lift(tokens.ink),
          ),
          child: ClipRRect(
            borderRadius: AppRadii.lgAll,
            child: ColoredBox(
              color: tokens.brandDeep,
              child: AspectRatio(
                aspectRatio:
                    controller.value.aspectRatio > 0
                        ? controller.value.aspectRatio
                        : 16 / 9,
                child: VideoPlayer(controller),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Text(
          widget.channel.name,
          textAlign: TextAlign.center,
          style: AppTextStyles.display(
            context,
            fontSize: 18,
            color: tokens.ink,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Center(
          child: HintPill(
            text: context.tr('broadcast_live'),
            icon: Icons.sensors_rounded,
            tone: HintTone.success,
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        // The controls float on the page, not inside a card: real glass.
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AppIconButton(
              tooltip: context.tr(
                controller.value.volume == 0 ? 'unmute' : 'mute',
              ),
              size: 52,
              icon:
                  controller.value.volume == 0
                      ? Icons.volume_off_rounded
                      : Icons.volume_up_rounded,
              onPressed: () async {
                await controller.setVolume(
                  controller.value.volume == 0 ? 1 : 0,
                );
                if (mounted) {
                  setState(() {});
                }
              },
            ),
            const SizedBox(width: AppSpacing.xl),
            AppIconButton(
              tooltip: context.tr(
                controller.value.isPlaying ? 'pause' : 'play',
              ),
              size: 72,
              iconSize: 34,
              prominent: true,
              icon:
                  controller.value.isPlaying
                      ? Icons.pause_rounded
                      : Icons.play_arrow_rounded,
              onPressed: () async {
                if (controller.value.isPlaying) {
                  await controller.pause();
                } else {
                  await controller.play();
                }
                if (mounted) {
                  setState(() {});
                }
              },
            ),
          ],
        ),
      ],
    );
  }

  Widget _failure(AppTokens tokens) {
    return Column(
      key: const ValueKey('failure'),
      mainAxisSize: MainAxisSize.min,
      children: [
        const AppIconTile(
          Icons.cloud_off_rounded,
          role: AppIconRole.feature,
          tone: AppIconTone.neutral,
        ),
        const SizedBox(height: AppSpacing.lg),
        Text(
          context.tr(_errorKey ?? 'broadcast_failed'),
          textAlign: TextAlign.center,
          style: AppTextStyles.body(
            context,
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: tokens.ink,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          context.tr('broadcast_channel_down_desc'),
          textAlign: TextAlign.center,
          style: AppTextStyles.caption(context, color: tokens.inkMuted),
        ),
        const SizedBox(height: AppSpacing.xl),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            AppGlassButton(
              label: context.tr('retry'),
              icon: Icons.refresh_rounded,
              style: AppButtonStyle.primary,
              onPressed: _start,
            ),
            if (_errorDetail != null)
              AppGlassButton(
                label: context.tr('details'),
                style: AppButtonStyle.quiet,
                onPressed:
                    () => AppDialog.show<void>(
                      context: context,
                      title: context.tr('details'),
                      content: SingleChildScrollView(
                        child: SelectableText(
                          _errorDetail!,
                          textDirection: TextDirection.ltr,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 12,
                          ),
                        ),
                      ),
                      actions: [
                        AppDialogAction<void>(
                          label: context.tr('close'),
                          isPrimary: true,
                        ),
                      ],
                    ),
              ),
          ],
        ),
      ],
    );
  }
}
