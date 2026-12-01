import 'package:flutter/material.dart';

import '../localization/app_localizations.dart';
import '../services/seasonal_theme.dart';
import '../theme/app_text_styles.dart';
import '../theme/design_tokens.dart';
import 'photo_card_background.dart';

/// The card that appears in Ramadan and on the two Eids.
///
/// Each season gets its **own** photograph, not one picture tinted four ways:
/// Ramadan is a lantern glowing in the dark, the last ten nights are a sky
/// thick with stars, Fitr is a bright festive sky, and Adha is a dune at dusk.
/// Reusing one composition and swapping the palette is what makes seasonal
/// theming feel like a checkbox rather than an occasion. The photographs sit
/// under a deep scrim (see [PhotoCardBackground]); the season's own gradient is
/// what shows until the picture is ready, and if it never is.
class SeasonalBanner extends StatelessWidget {
  const SeasonalBanner({super.key, required this.event, this.hijriDay});

  final SeasonalEvent event;

  /// Day of the month, shown when it is Ramadan.
  final int? hijriDay;

  /// The photograph each season lies on.
  static CardPhoto photoFor(SeasonalEvent event) {
    switch (event) {
      case SeasonalEvent.ramadan:
        return CardPhoto.ramadan;
      case SeasonalEvent.lastTenNights:
        return CardPhoto.night;
      case SeasonalEvent.eidFitr:
        return CardPhoto.eid;
      case SeasonalEvent.eidAdha:
        return CardPhoto.dunes;
      case SeasonalEvent.none:
        return CardPhoto.ramadan;
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = SeasonalTheme.paletteFor(event);
    if (palette == null) {
      return const SizedBox.shrink();
    }

    final tokens = context.tokens;
    final onCard = PhotoCardBackground.ink;

    return SizedBox(
      width: double.infinity,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: AppRadii.lgAll,
          boxShadow: AppShadows.lift(tokens.ink),
        ),
        child: PhotoCardBackground(
          photo: photoFor(event),
          fallback: palette.bannerColors,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 132),
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(20, 16, 20, 16),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr(SeasonalTheme.greetingKey(event)),
                    style: AppTextStyles.display(
                      context,
                      fontSize: 23,
                      fontWeight: FontWeight.w700,
                      color: onCard,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    context.tr(SeasonalTheme.subtitleKey(event)),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.caption(
                      context,
                      color: PhotoCardBackground.inkMuted,
                    ),
                  ),
                  if (hijriDay != null) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: palette.accentBright.withValues(alpha: 0.22),
                        borderRadius: AppRadii.pillAll,
                      ),
                      child: Text(
                        AppLocalizations.translate(
                          Localizations.localeOf(context).languageCode,
                          'ramadan_day',
                          replacements: {'day': hijriDay!.toString()},
                        ),
                        style: AppTextStyles.caption(
                          context,
                          color: palette.accentBright,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
