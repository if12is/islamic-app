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

/// Where each reciter's photograph comes from. Mirrors
/// `assets/images/reciters/CREDITS.md`; `test/reciter_artwork_test.dart` keeps
/// the two and [ReciterArtwork.photoByVoice] from drifting apart.
class ReciterPhotoCredit {
  const ReciterPhotoCredit({
    required this.photo,
    required this.nameAr,
    required this.title,
    required this.author,
    required this.licence,
    required this.licenceUrl,
    required this.source,
  });

  /// The file name in `assets/images/reciters/`, without the extension.
  final String photo;
  final String nameAr;

  /// The title of the work on its source page.
  final String title;
  final String author;
  final String licence;
  final String licenceUrl;

  /// The Wikimedia Commons file page.
  final String source;
}

const List<ReciterPhotoCredit> kReciterPhotoCredits = [
  ReciterPhotoCredit(
    photo: 'abdulbasit',
    nameAr: 'عبد الباسط عبد الصمد',
    title: 'Abdul Basit Abd us-Samad in South Africa in 1966 (3) (cropped)',
    author: 'Unknown author (Muslim News, 1966)',
    licence: 'Public domain (South Africa)',
    licenceUrl: 'https://commons.wikimedia.org/wiki/Template:PD-South-Africa',
    source:
        'https://commons.wikimedia.org/wiki/File:Abdul_Basit_Abd_us-Samad_in_South_Africa_in_1966_(3)_(cropped).jpg',
  ),
  ReciterPhotoCredit(
    photo: 'banna',
    nameAr: 'محمود علي البنا',
    title:
        'President Sadat welcomes Sheikh Mahmoud Ali al-Banna at a religious celebration (cropped)',
    author: 'Unknown author',
    licence: 'Public domain (Egypt)',
    licenceUrl: 'https://commons.wikimedia.org/wiki/Template:PD-Egypt',
    source:
        'https://commons.wikimedia.org/wiki/File:President_Sadat_welcomes_Sheikh_Mahmoud_Ali_al-Banna_at_a_religious_celebration_(cropped).jpg',
  ),
  ReciterPhotoCredit(
    photo: 'husary',
    nameAr: 'محمود خليل الحصري',
    title: 'بطاقة شخصية لمحمود خليل الحصري',
    author: 'Egyptian government (identity card, 1973)',
    licence: 'Public domain (Egypt)',
    licenceUrl: 'https://commons.wikimedia.org/wiki/Template:PD-Egypt',
    source:
        'https://commons.wikimedia.org/wiki/File:%D8%A8%D8%B7%D8%A7%D9%82%D8%A9_%D8%B4%D8%AE%D8%B5%D9%8A%D8%A9_%D9%84%D9%85%D8%AD%D9%85%D9%88%D8%AF_%D8%AE%D9%84%D9%8A%D9%84_%D8%A7%D9%84%D8%AD%D8%B5%D8%B1%D9%8A.png',
  ),
  ReciterPhotoCredit(
    photo: 'minshawi',
    nameAr: 'محمد صديق المنشاوي',
    title: 'Al-Minshawi 1954',
    author: 'Unknown author (Radio Magazine, 1954)',
    licence: 'Public domain (Egypt)',
    licenceUrl: 'https://commons.wikimedia.org/wiki/Template:PD-Egypt',
    source: 'https://commons.wikimedia.org/wiki/File:Al-Minshawi_1954.jpg',
  ),
  ReciterPhotoCredit(
    photo: 'mustafa_ismail',
    nameAr: 'مصطفى إسماعيل',
    title: 'Mustafa Ismail (1)',
    author: 'Unknown author (via iqna.ir)',
    licence: 'Public domain (Egypt)',
    licenceUrl: 'https://commons.wikimedia.org/wiki/Template:PD-Egypt',
    source: 'https://commons.wikimedia.org/wiki/File:Mustafa_Ismail_(1).jpg',
  ),
  ReciterPhotoCredit(
    photo: 'neana',
    nameAr: 'أحمد نعينع',
    title:
        "Ahmad Noaina in International Quran Competition's participants Meeting With Ali Khamenei01 (cropped)",
    author: 'khamenei.ir',
    licence: 'CC BY 4.0',
    licenceUrl: 'https://creativecommons.org/licenses/by/4.0/',
    source:
        'https://commons.wikimedia.org/wiki/File:Ahmad_Noaina_in_International_Quran_Competition%27s_participants_Meeting_With_Ali_Khamenei01_(cropped).jpg',
  ),
  ReciterPhotoCredit(
    photo: 'qatami',
    nameAr: 'ناصر القطامي',
    title: 'صورة شخصية الشيخ ناصر القطامي',
    author: 'Ayman Dhu al-Ghina (أيمن ذو الغنى)',
    licence: 'CC BY-SA 4.0',
    licenceUrl: 'https://creativecommons.org/licenses/by-sa/4.0/',
    source:
        'https://commons.wikimedia.org/wiki/File:%D8%B5%D9%88%D8%B1%D8%A9_%D8%B4%D8%AE%D8%B5%D9%8A%D8%A9_%D8%A7%D9%84%D8%B4%D9%8A%D8%AE_%D9%86%D8%A7%D8%B5%D8%B1_%D8%A7%D9%84%D9%82%D8%B7%D8%A7%D9%85%D9%8A.jpg',
  ),
  ReciterPhotoCredit(
    photo: 'refaat',
    nameAr: 'محمد رفعت',
    title: "Muhammad Rif'at",
    author: 'Unknown author (1930s)',
    licence: 'Public domain (Egypt)',
    licenceUrl: 'https://commons.wikimedia.org/wiki/Template:PD-Egypt',
    source: 'https://commons.wikimedia.org/wiki/File:Muhammad_Rif%27at.jpg',
  ),
  ReciterPhotoCredit(
    photo: 'shuraim',
    nameAr: 'سعود الشريم',
    title:
        'The IMAM of Holy Mosque in Makka Al Mukarramah, Saudi Arabia, Sheikh Dr. Saud Bin Ibrahem Al Shuraim meeting the Vice President, Shri Mohd. Hamid Ansari, in New Delhi on March 03, 2012 (cropped)',
    author:
        "Vice President's Secretariat, Government of India, via Press Information Bureau (http://pib.nic.in/newsite/photo.aspx?photoid=39566)",
    licence: 'GODL-India',
    licenceUrl:
        'https://data.gov.in/sites/default/files/Gazette_Notification_OGDL.pdf',
    source:
        'https://commons.wikimedia.org/wiki/File:The_IMAM_of_Holy_Mosque_in_Makka_Al_Mukarramah,_Saudi_Arabia,_Sheikh_Dr._Saud_Bin_Ibrahem_Al_Shuraim_meeting_the_Vice_President,_Shri_Mohd._Hamid_Ansari,_in_New_Delhi_on_March_03,_2012_(cropped).jpg',
  ),
  ReciterPhotoCredit(
    photo: 'sudais',
    nameAr: 'عبد الرحمن السديس',
    title:
        'Shaikh Abdur Rahman Abdul Aziz al Sudais in New Delhi on March 24, 2011',
    author:
        "Prime Minister's Office, Government of India, via Press Information Bureau (http://pib.nic.in/newsite/photo.aspx?photoid=34241)",
    licence: 'GODL-India',
    licenceUrl:
        'https://data.gov.in/sites/default/files/Gazette_Notification_OGDL.pdf',
    source:
        'https://commons.wikimedia.org/wiki/File:Shaikh_Abdur_Rahman_Abdul_Aziz_al_Sudais_in_New_Delhi_on_March_24,_2011.jpg',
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
        // The reciters shown on the now-playing artwork. Mirrors
        // assets/images/reciters/CREDITS.md.
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: Text(
            context.tr('photo_credits_reciters'),
            style: AppTextStyles.display(
              context,
              fontSize: 17,
              color: tokens.ink,
            ),
          ),
        ),
        for (final credit in kReciterPhotoCredits)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  credit.nameAr,
                  style: AppTextStyles.display(
                    context,
                    fontSize: 15,
                    color: tokens.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      '${credit.title}\n${credit.author} · ${credit.licence}'
                      ' · cropped and resized\n'
                      '${credit.source}\n${credit.licenceUrl}',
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
