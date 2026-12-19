import 'package:flutter/material.dart';

import '../localization/app_localizations.dart';
import '../share/share_photos.dart';
import '../theme/app_text_styles.dart';
import '../theme/design_tokens.dart';
import 'app_overlays.dart';
import 'photo_card_background.dart';

/// Where each card photograph comes from. Mirrors
/// `assets/images/cards/CREDITS.md`; `test/photo_card_test.dart` keeps the two
/// and the [CardPhoto] enum from drifting apart.
class PhotoCredit {
  const PhotoCredit({
    required this.photo,
    required this.title,
    required this.author,
    required this.licence,
    required this.source,
  });

  final CardPhoto photo;

  /// The title of the work on its source page.
  final String title;
  final String author;

  /// "CC0" (public-domain dedication) or "CC BY 3.0" / "CC BY 4.0" (attribution).
  final String licence;

  /// The page the file was taken from (always Wikimedia Commons).
  final String source;
}

const List<PhotoCredit> kPhotoCredits = [
  PhotoCredit(
    photo: CardPhoto.quran,
    title: "Opening pages from the Qur'an by Khayr al-Din al-Mar‘ashi",
    author: 'Hayreddin Mar‘aşî (Dallas Museum of Art collection)',
    licence: 'CC0',
    source:
        'https://commons.wikimedia.org/wiki/File:Opening_pages_from_the_Qur%27an_by_Khayr_al-Din_al-Mar%E2%80%98ashi.jpg',
  ),
  PhotoCredit(
    photo: CardPhoto.morning,
    title: 'Reflection of the sky at sunrise, Sanur, Bali, Indonesia',
    author: 'Hariyono Suwardi',
    licence: 'CC0',
    source:
        'https://commons.wikimedia.org/wiki/File:Reflection_of_the_sky_at_sunrise,_Sanur,_Bali,_Indonesia.jpg',
  ),
  PhotoCredit(
    photo: CardPhoto.dusk,
    title: 'Blue Mosque In Dawn',
    author: 'Nithi Ruangpisit',
    licence: 'CC BY 3.0',
    source:
        'https://commons.wikimedia.org/wiki/File:Blue_Mosque_In_Dawn_(122678105).jpeg',
  ),
  PhotoCredit(
    photo: CardPhoto.haramain,
    title: "Medium shot of the Green Dome at The Prophet's Mosque",
    author: 'TheHadiRahim',
    licence: 'CC0',
    source:
        'https://commons.wikimedia.org/wiki/File:Medium_shot_of_the_Green_Dome_at_The_Prophet%27s_Mosque_(Al_Masjid-e-Nabawi).jpg',
  ),
  PhotoCredit(
    photo: CardPhoto.ayah,
    title: 'Doha West Bay Jamia Mosque Interior Dome 1',
    author: 'Zairon',
    licence: 'CC BY 4.0',
    source:
        'https://commons.wikimedia.org/wiki/File:Doha_West_Bay_Jamia_Mosque_Interior_Dome_1.jpg',
  ),
  PhotoCredit(
    photo: CardPhoto.ramadan,
    title: 'Lanterns Illuminated',
    author: 'Basmala Ahmed Abd0',
    licence: 'CC0',
    source: 'https://commons.wikimedia.org/wiki/File:Lanterns_Illuminated.jpg',
  ),
  PhotoCredit(
    photo: CardPhoto.night,
    title: 'Stars and Milky Way over Åbyfjorden 2',
    author: 'W.carter',
    licence: 'CC0',
    source:
        'https://commons.wikimedia.org/wiki/File:Stars_and_Milky_Way_over_%C3%85byfjorden_2.jpg',
  ),
  PhotoCredit(
    photo: CardPhoto.eid,
    title: 'Crescent moon 2025',
    author: 'gjdonatiello',
    licence: 'CC0',
    source: 'https://commons.wikimedia.org/wiki/File:Crescent_moon_2025.jpg',
  ),
  PhotoCredit(
    photo: CardPhoto.dunes,
    title: 'Muscat desert sunset (Unsplash)',
    author: 'Giorgio Parravicini',
    licence: 'CC0',
    source:
        'https://commons.wikimedia.org/wiki/File:Muscat_desert_sunset_(Unsplash).jpg',
  ),
];

/// The "Photo credits" sheet: every photograph the dashboard cards lie on, who
/// took it and under what licence.
class PhotoCreditsSheet {
  PhotoCreditsSheet._();

  static Future<void> show(BuildContext context) {
    return AppSheet.show<void>(
      context: context,
      title: context.tr('photo_credits'),
      builder: (sheetContext) => const _CreditsList(),
    );
  }
}

class _CreditsList extends StatelessWidget {
  const _CreditsList();

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    return ListView(
      shrinkWrap: true,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: Text(
            context.tr('photo_credits_intro'),
            style: AppTextStyles.caption(context, color: tokens.inkMuted),
          ),
        ),
        for (final credit in kPhotoCredits)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr('photo_for_${credit.photo.file}'),
                  style: AppTextStyles.display(
                    context,
                    fontSize: 15,
                    color: tokens.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Directionality(
                  // Titles, names and licences are Latin script.
                  textDirection: TextDirection.ltr,
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      '${credit.title}\n${credit.author} · ${credit.licence}',
                      style: AppTextStyles.caption(
                        context,
                        color: tokens.inkMuted,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        // The backgrounds offered when sharing a verse, a dhikr, the imsakiya
        // or a video. Mirrors assets/images/share/CREDITS.md;
        // test/share_system_test.dart keeps the three in step.
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: Text(
            context.tr('photo_credits_share'),
            style: AppTextStyles.display(
              context,
              fontSize: 17,
              color: tokens.ink,
            ),
          ),
        ),
        for (final photo in SharePhotos.all)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  '${photo.code} · ${photo.en} — ${photo.author} · ${photo.licence}',
                  style: AppTextStyles.caption(context, color: tokens.inkMuted),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
