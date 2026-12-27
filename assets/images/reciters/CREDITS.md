# Reciter photographs

Shown, with the app's mark, as the artwork of the media notification, lock screen
and system media controls (see `lib/core/services/reciter_artwork.dart`). All
come from Wikimedia Commons; the licence, author and identity were read from each
file page. Every file here was only cropped to a square around the face and resized
to 512x512 WebP; nothing was retouched or recoloured. The two licensed photographs
below keep their licence in the cropped form (CC BY-SA for `qatami.webp`). The badge
is drawn on the device at run time and is not part of these files. The app lists the
same credits under Settings -> Photo credits (`lib/core/widgets/photo_credits.dart`).

| File | Reciter | Title | Author | Licence | Source | Identity |
|---|---|---|---|---|---|---|
| `abdulbasit.webp` | عبد الباسط عبد الصمد | Abdul Basit Abd us-Samad in South Africa in 1966 (3) (cropped) | Unknown author (Muslim News, 1966) | [Public domain (South Africa)](https://commons.wikimedia.org/wiki/Template:PD-South-Africa) | https://commons.wikimedia.org/wiki/File:Abdul_Basit_Abd_us-Samad_in_South_Africa_in_1966_(3)_(cropped).jpg | File description names him (Cape Town, 1966); Commons category; lead image of his Wikidata item Q308535; used in his English Wikipedia article |
| `banna.webp` | محمود علي البنا | President Sadat welcomes Sheikh Mahmoud Ali al-Banna at a religious celebration (cropped) | Unknown author | [Public domain (Egypt)](https://commons.wikimedia.org/wiki/Template:PD-Egypt) | https://commons.wikimedia.org/wiki/File:President_Sadat_welcomes_Sheikh_Mahmoud_Ali_al-Banna_at_a_religious_celebration_(cropped).jpg | Title and description name him (Desouk, 1979); Commons category; Wikidata Q12241284 image; used in his English Wikipedia article |
| `husary.webp` | محمود خليل الحصري | بطاقة شخصية لمحمود خليل الحصري | Egyptian government (identity card, 1973) | [Public domain (Egypt)](https://commons.wikimedia.org/wiki/Template:PD-Egypt) | https://commons.wikimedia.org/wiki/File:%D8%A8%D8%B7%D8%A7%D9%82%D8%A9_%D8%B4%D8%AE%D8%B5%D9%8A%D8%A9_%D9%84%D9%85%D8%AD%D9%85%D9%88%D8%AF_%D8%AE%D9%84%D9%8A%D9%84_%D8%A7%D9%84%D8%AD%D8%B5%D8%B1%D9%8A.png | The identity card itself carries his full name, birth date and post; Commons category |
| `minshawi.webp` | محمد صديق المنشاوي | Al-Minshawi 1954 | Unknown author (Radio Magazine, 1954) | [Public domain (Egypt)](https://commons.wikimedia.org/wiki/Template:PD-Egypt) | https://commons.wikimedia.org/wiki/File:Al-Minshawi_1954.jpg | Description cites Radio Magazine of 12 June 1954 about him; Commons category; used in his English Wikipedia article |
| `mustafa_ismail.webp` | مصطفى إسماعيل | Mustafa Ismail (1) | Unknown author (via iqna.ir) | [Public domain (Egypt)](https://commons.wikimedia.org/wiki/Template:PD-Egypt) | https://commons.wikimedia.org/wiki/File:Mustafa_Ismail_(1).jpg | Title, description and category name him; used in his English Wikipedia article |
| `neana.webp` | أحمد نعينع | Ahmad Noaina in International Quran Competition's participants Meeting With Ali Khamenei01 (cropped) | khamenei.ir | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) | https://commons.wikimedia.org/wiki/File:Ahmad_Noaina_in_International_Quran_Competition%27s_participants_Meeting_With_Ali_Khamenei01_(cropped).jpg | Title, description and category name him; licence reviewed on Commons (2017) |
| `qatami.webp` | ناصر القطامي | صورة شخصية الشيخ ناصر القطامي | Ayman Dhu al-Ghina (أيمن ذو الغنى) | [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/) | https://commons.wikimedia.org/wiki/File:%D8%B5%D9%88%D8%B1%D8%A9_%D8%B4%D8%AE%D8%B5%D9%8A%D8%A9_%D8%A7%D9%84%D8%B4%D9%8A%D8%AE_%D9%86%D8%A7%D8%B5%D8%B1_%D8%A7%D9%84%D9%82%D8%B7%D8%A7%D9%85%D9%8A.jpg | Photographer’s own camera file naming him, with other pictures of him from the same day; Commons category; used in his Arabic Wikipedia article |
| `refaat.webp` | محمد رفعت | Muhammad Rif'at | Unknown author (1930s) | [Public domain (Egypt)](https://commons.wikimedia.org/wiki/Template:PD-Egypt) | https://commons.wikimedia.org/wiki/File:Muhammad_Rif%27at.jpg | Description and category name him; used in his English Wikipedia article |

The public-domain files need no credit; they are listed anyway. `neana.webp` (CC BY)
and `qatami.webp` (CC BY-SA) must keep their credit - the in-app list does.

To add a photograph: take it only from Commons under CC0, public domain, CC BY or
CC BY-SA, confirm who it shows from the file page (never from the face), add the
512x512 WebP here, a row to this table and to `kReciterPhotoCredits`, the ids in
`ReciterArtwork.photoByVoice`, raise `ReciterArtwork.version` if a file that already
shipped changes, and run `flutter test test/reciter_artwork_test.dart`.
