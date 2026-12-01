import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../../../core/utils/geo.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon_tile.dart';
import '../../../../core/widgets/app_overlays.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/app_section.dart';
import '../../../../shared/providers/app_providers.dart';
import '../../domain/nearby_mosque.dart';
import '../providers/maps_key_provider.dart';
import '../providers/nearby_mosques_provider.dart';
import '../../domain/mosque_map.dart';
import '../widgets/mosque_map_view.dart';
import '../widgets/mosque_radar.dart';

/// The mosques around you: a map, and a list sorted by distance.
///
/// Two sources, because neither one is enough on its own. The list comes from
/// OpenStreetMap and is what knows how far each mosque is and which way to
/// walk — but OSM is drawn by volunteers, and in most Egyptian cities it is
/// nearly empty. The map above it is Google's, through the one part of Maps
/// Platform that is free and uncapped, and it shows the mosques OSM has never
/// been told about. Below both sits a button that hands the whole search to
/// whichever maps app is already installed, which is the only part that works
/// with no key at all.
///
/// Where there is no map (the web, or a build without a key) the plan of the
/// same list takes its place, so the screen always has something to point at.
class NearbyMosquesPage extends ConsumerStatefulWidget {
  const NearbyMosquesPage({super.key});

  static Future<void> open(BuildContext context) {
    return Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const NearbyMosquesPage()));
  }

  @override
  ConsumerState<NearbyMosquesPage> createState() => _NearbyMosquesPageState();
}

class _NearbyMosquesPageState extends ConsumerState<NearbyMosquesPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(nearbyMosquesProvider.notifier).load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final state = ref.watch(nearbyMosquesProvider);
    final language = Localizations.localeOf(context).languageCode;
    final coordinates = ref.watch(currentLocationCoordinatesProvider).value;
    // Watched so the map appears the moment a key is pasted.
    ref.watch(mapsKeyProvider);

    return AppScaffold(
      title: 'nearby_mosques',
      showBack: true,
      actions: [
        AppIconButton(
          tooltip: context.tr('refresh'),
          icon: Icons.refresh_rounded,
          onPressed:
              state.loading
                  ? null
                  : () => ref
                      .read(nearbyMosquesProvider.notifier)
                      .load(refresh: true),
        ),
      ],
      body: Builder(
        builder:
            (context) => ListView(
              padding: AppScaffold.scrollPaddingOf(context),
              children: [
                PillSelector<int>(
                  value: state.radiusMetres,
                  onChanged:
                      (value) => ref
                          .read(nearbyMosquesProvider.notifier)
                          .setRadius(value),
                  options: [
                    for (final metres in MosqueSearch.radiusChoices)
                      PillOption(
                        value: metres,
                        label: _radiusLabel(context, metres),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),

                // The map goes above the list, and is drawn whatever the
                // search returned. It is the part that knows about the
                // mosques Overpass has never been told exist.
                if (MosqueMapView.isAvailable && coordinates != null) ...[
                  MosqueMapView(
                    latitude: coordinates.latitude,
                    longitude: coordinates.longitude,
                    radiusMetres: state.radiusMetres,
                    language: language,
                    overlay: _MapChip(
                      text: _radiusLabel(context, state.radiusMetres),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                ] else ...[
                  if (!kIsWeb && coordinates != null) ...[
                    const _MapsKeyCard(),
                    const SizedBox(height: AppSpacing.lg),
                  ],
                  if (!state.loading &&
                      state.failure == null &&
                      state.mosques.isNotEmpty) ...[
                    MosqueRadar(
                      mosques: state.mosques,
                      radiusMetres: state.radiusMetres,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                  ],
                ],

                if (state.loading)
                  const _Waiting()
                else if (state.failure != null)
                  _Problem(
                    messageKey:
                        MosqueLookupException(state.failure!).messageKey,
                    onRetry:
                        () => ref
                            .read(nearbyMosquesProvider.notifier)
                            .load(refresh: true),
                  )
                else if (state.searchedAndEmpty)
                  _Empty(radiusMetres: state.radiusMetres)
                else ...[
                  _Summary(state: state),
                  const SizedBox(height: AppSpacing.md),
                  for (final mosque in state.mosques) ...[
                    _MosqueRow(
                      mosque: mosque,
                      language: language,
                      fromLatitude: coordinates?.latitude,
                      fromLongitude: coordinates?.longitude,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                ],

                // Offered whatever the search returned, not only when it
                // returned nothing. A short list is the more misleading case:
                // it looks like the whole answer, and in a thinly mapped city
                // it is a fraction of one. This says so, and hands the search
                // to the app that has the rest of it.
                if (!state.loading) ...[
                  const SizedBox(height: AppSpacing.md),
                  _SearchElsewhere(
                    latitude: coordinates?.latitude,
                    longitude: coordinates?.longitude,
                    sparse: state.mosques.length < 4,
                  ),
                ],

                if (state.mosques.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    context.tr('mosques_attribution'),
                    textAlign: TextAlign.center,
                    style: AppTextStyles.caption(
                      context,
                      color: tokens.inkFaint,
                      fontSize: 11,
                    ),
                  ),
                ],
              ],
            ),
      ),
    );
  }

  String _radiusLabel(BuildContext context, int metres) {
    if (metres < 1000) {
      return localizeDigits(context, '$metres ${context.tr('unit_metre')}');
    }
    return localizeDigits(
      context,
      '${metres ~/ 1000} ${context.tr('unit_km')}',
    );
  }
}

/// A small label floating over the map.
class _MapChip extends StatelessWidget {
  const _MapChip({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tokens.surface.withValues(alpha: 0.9),
        borderRadius: AppRadii.pillAll,
        boxShadow: AppShadows.soft(tokens.ink),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xs + 2,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.radar_rounded, size: 16, color: tokens.brand),
            const SizedBox(width: 6),
            Text(
              text,
              style: AppTextStyles.caption(context, color: tokens.ink),
            ),
          ],
        ),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.state});

  final NearbyMosquesState state;

  @override
  Widget build(BuildContext context) {
    final result = state.result;
    if (result == null) {
      return const SizedBox.shrink();
    }

    final tokens = context.tokens;
    final language = Localizations.localeOf(context).languageCode;
    final count = state.mosques.length;
    final capped = count >= MosqueSearch.maxShown;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            localizeDigits(
              context,
              AppLocalizations.translate(
                language,
                capped ? 'mosques_found_capped' : 'mosques_found',
                replacements: {'count': '$count'},
              ),
            ),
            style: AppTextStyles.body(
              context,
              fontSize: 14,
              fontWeight: FontWeight.w700,
              height: 1.5,
              color: tokens.ink,
            ),
          ),
          if (result.fromCache) ...[
            const SizedBox(height: AppSpacing.xs),
            // Saying when the list was gathered matters more than it looks: a
            // cached answer shown as live is a promise the app cannot keep
            // once a mosque has opened or closed since.
            Text(
              context.tr('mosques_from_cache'),
              style: AppTextStyles.caption(
                context,
                color: tokens.inkMuted,
                fontSize: 12,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MosqueRow extends StatelessWidget {
  const _MosqueRow({
    required this.mosque,
    required this.language,
    required this.fromLatitude,
    required this.fromLongitude,
  });

  final NearbyMosque mosque;
  final String language;
  final double? fromLatitude;
  final double? fromLongitude;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final name = mosque.displayName(language);

    return AppCard(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.lg,
        AppSpacing.sm + 2,
        AppSpacing.sm,
        AppSpacing.sm + 2,
      ),
      onTap: () => _open(context),
      child: Row(
        children: [
          _Arrow(bearing: mosque.bearing, musalla: mosque.isMusalla),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name.isEmpty
                      ? context.tr(
                        mosque.isMusalla ? 'musalla_unnamed' : 'mosque_unnamed',
                      )
                      : name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.body(
                    context,
                    fontSize: 15,
                    height: 1.5,
                    fontWeight: FontWeight.w700,
                    color: tokens.ink,
                  ),
                ),
                Text(
                  localizeDigits(
                    context,
                    [
                      if (mosque.isMusalla) context.tr('musalla'),
                      _distance(context, mosque.distanceMetres),
                      context.tr(_octantKey(mosque.bearing)),
                      if (mosque.street.isNotEmpty) mosque.street,
                    ].join(' · '),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.caption(
                    context,
                    color: tokens.inkMuted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          AppIconButton(
            icon: Icons.directions_rounded,
            tooltip: context.tr('mosques_directions'),
            flat: true,
            onPressed: () => _open(context, directions: true),
          ),
        ],
      ),
    );
  }

  /// Hand the place to whatever maps app is installed.
  ///
  /// `geo:` is the intent every Android maps app registers for, so the user
  /// keeps their own choice of app. When nothing answers it — a phone with no
  /// maps app, or the web build — the OpenStreetMap page is the fallback, and
  /// that is a real page rather than a dead end.
  Future<void> _open(BuildContext context, {bool directions = false}) async {
    final failed = context.tr('mosques_open_failed');

    final targets = <Uri>[
      if (directions && fromLatitude != null && fromLongitude != null)
        mosque.directionsUri(fromLatitude!, fromLongitude!),
      if (!directions) mosque.geoUri,
      mosque.webMapUri,
    ];

    for (final uri in targets) {
      try {
        if (await launchUrl(uri, mode: LaunchMode.externalApplication)) {
          return;
        }
      } catch (_) {
        // Try the next one rather than reporting a failure that has a
        // perfectly good alternative waiting behind it.
      }
    }

    if (context.mounted) {
      AppToast.show(context, failed, type: AppToastType.error);
    }
  }

  static String _distance(BuildContext context, double metres) {
    if (metres < 1000) {
      return '${metres.round()} ${context.tr('unit_metre')}';
    }
    return '${(metres / 1000).toStringAsFixed(1)} ${context.tr('unit_km')}';
  }

  static String _octantKey(double bearing) =>
      const [
        'compass_n',
        'compass_ne',
        'compass_e',
        'compass_se',
        'compass_s',
        'compass_sw',
        'compass_w',
        'compass_nw',
      ][Geo.compassOctant(bearing)];
}

/// A needle pointing the way, which reads faster than a compass word.
class _Arrow extends StatelessWidget {
  const _Arrow({required this.bearing, required this.musalla});

  final double bearing;
  final bool musalla;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    final box = AppIconTile.boxFor(AppIconRole.row);

    return Container(
      width: box,
      height: box,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: (musalla ? tokens.inkMuted : tokens.brand).withValues(
          alpha: 0.12,
        ),
        borderRadius: BorderRadius.circular(box / 3),
      ),
      // Not AppIconTile, because the glyph turns: the bearing is measured
      // from north and the arrow points up, so the rotation is the bearing
      // itself. Everything around it is the tile's own geometry.
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: bearing),
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeOutBack,
        builder:
            (context, value, child) =>
                Transform.rotate(angle: value * math.pi / 180, child: child),
        child: Icon(
          Icons.navigation_rounded,
          size: AppIconTile.glyphFor(AppIconRole.row),
          color: musalla ? tokens.inkMuted : tokens.brand,
        ),
      ),
    );
  }
}

class _Waiting extends StatelessWidget {
  const _Waiting();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxl),
      child: Column(
        children: [
          const AppProgress.circular(size: 28),
          const SizedBox(height: AppSpacing.lg),
          Text(
            context.tr('mosques_searching'),
            textAlign: TextAlign.center,
            style: AppTextStyles.caption(
              context,
              color: context.tokens.inkMuted,
              fontSize: 13.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _Problem extends StatelessWidget {
  const _Problem({required this.messageKey, required this.onRetry});

  final String messageKey;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const AppIconTile(
                Icons.cloud_off_rounded,
                role: AppIconRole.row,
                tone: AppIconTone.neutral,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  context.tr(messageKey),
                  style: AppTextStyles.body(context, fontSize: 14, height: 1.6),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: AppGlassButton(
              label: context.tr('retry'),
              icon: Icons.refresh_rounded,
              style: AppButtonStyle.primary,
              onPressed: onRetry,
            ),
          ),
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.radiusMetres});

  final int radiusMetres;

  @override
  Widget build(BuildContext context) {
    final language = Localizations.localeOf(context).languageCode;
    final distance =
        radiusMetres < 1000
            ? '$radiusMetres ${context.tr('unit_metre')}'
            : '${radiusMetres ~/ 1000} ${context.tr('unit_km')}';

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const AppIconTile(
                Icons.mosque_outlined,
                role: AppIconRole.row,
                tone: AppIconTone.neutral,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  localizeDigits(
                    context,
                    AppLocalizations.translate(
                      language,
                      'mosques_none',
                      replacements: {'distance': distance},
                    ),
                  ),
                  style: AppTextStyles.body(context, fontSize: 14, height: 1.6),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          // The distinction that matters: the area was not surveyed and found
          // empty, it was never drawn. Saying "no mosque near you" without
          // that would be a claim about the world made from a gap in a map.
          Text(
            context.tr('mosques_none_hint'),
            style: AppTextStyles.caption(
              context,
              color: context.tokens.inkMuted,
            ),
          ),
        ],
      ),
    );
  }
}

/// One tap to the maps app, which in most of the world knows more mosques than
/// OpenStreetMap does.
class _SearchElsewhere extends StatelessWidget {
  const _SearchElsewhere({
    required this.latitude,
    required this.longitude,
    required this.sparse,
  });

  final double? latitude;
  final double? longitude;

  /// Whether the list came back thin enough to be worth warning about.
  final bool sparse;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    if (latitude == null || longitude == null) {
      return const SizedBox.shrink();
    }

    return AppCard(
      accent:
          sparse
              ? Color.alphaBlend(
                tokens.gold.withValues(alpha: tokens.isDark ? 0.16 : 0.14),
                tokens.surface,
              )
              : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const AppIconTile(
                Icons.travel_explore_rounded,
                role: AppIconRole.row,
                tone: AppIconTone.accent,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  context.tr('mosques_search_maps_title'),
                  style: AppTextStyles.body(
                    context,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    height: 1.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            context.tr(
              sparse ? 'mosques_coverage_thin' : 'mosques_search_maps_desc',
            ),
            style: AppTextStyles.caption(context, color: tokens.inkMuted),
          ),
          const SizedBox(height: AppSpacing.md),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: AppGlassButton(
              label: context.tr('mosques_search_maps'),
              icon: Icons.map_outlined,
              style: AppButtonStyle.accent,
              onPressed: () => _search(context),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _search(BuildContext context) async {
    final failed = context.tr('mosques_open_failed');
    // The search term follows the reader's language: a maps app searching for
    // "mosque" in Egypt finds fewer than one searching for "مسجد".
    final term = context.tr('mosque_search_term');

    for (final uri in [
      MosqueSearch.mapsSearchUri(latitude!, longitude!, term: term),
      MosqueSearch.webSearchUri(latitude!, longitude!, term: term),
    ]) {
      try {
        if (await launchUrl(uri, mode: LaunchMode.externalApplication)) {
          return;
        }
      } catch (_) {
        // Fall through to the next one.
      }
    }

    if (context.mounted) {
      AppToast.show(context, failed, type: AppToastType.error);
    }
  }
}

/// Asks for a Google Maps key when the build was made without one, so the map
/// can still be switched on from the phone. The key stays on the device.
class _MapsKeyCard extends ConsumerStatefulWidget {
  const _MapsKeyCard();

  @override
  ConsumerState<_MapsKeyCard> createState() => _MapsKeyCardState();
}

class _MapsKeyCardState extends ConsumerState<_MapsKeyCard> {
  final _controller = TextEditingController();
  bool _invalid = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final value = _controller.text.trim();
    if (!MosqueMap.looksLikeKey(value)) {
      setState(() => _invalid = true);
      return;
    }
    setState(() => _invalid = false);
    await ref.read(mapsKeyProvider.notifier).save(value);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const AppIconTile(
                Icons.map_rounded,
                role: AppIconRole.row,
                tone: AppIconTone.accent,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  context.tr('mosques_key_title'),
                  style: AppTextStyles.body(
                    context,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            context.tr('mosques_key_body'),
            style: AppTextStyles.caption(context),
          ),
          const SizedBox(height: AppSpacing.md),
          AppTextField(
            controller: _controller,
            hintText: 'AIza…',
            prefixIcon: Icons.vpn_key_rounded,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _save(),
          ),
          if (_invalid) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              context.tr('mosques_key_invalid'),
              style: AppTextStyles.caption(context, color: tokens.danger),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          AppGlassButton(
            label: context.tr('mosques_key_save'),
            icon: Icons.check_rounded,
            style: AppButtonStyle.primary,
            expand: true,
            onPressed: _save,
          ),
        ],
      ),
    );
  }
}
