# Card photographs

The large dashboard cards lie on these photographs (see
`lib/core/widgets/photo_card_background.dart`). All come from Wikimedia
Commons; licence and author were read from each file page's metadata. Every
file here was cropped to 2:1, resized to 900 px wide and re-encoded as WebP
(quality 66-72); nothing else was changed. The app lists the same credits under
Settings -> Photo credits (`lib/core/widgets/photo_credits.dart`).

| File | Used on | Title | Author | Licence | Source |
|---|---|---|---|---|---|
| `quran.webp` | Last-read card | Opening pages from the Qur'an by Khayr al-Din al-Mar‘ashi (a spread, cropped) | Hayreddin Mar‘aşî (Dallas Museum of Art collection) | CC0 1.0 | https://commons.wikimedia.org/wiki/File:Opening_pages_from_the_Qur%27an_by_Khayr_al-Din_al-Mar%E2%80%98ashi.jpg |
| `morning.webp` | Morning azkar card | Reflection of the sky at sunrise, Sanur, Bali, Indonesia | Hariyono Suwardi | CC0 1.0 | https://commons.wikimedia.org/wiki/File:Reflection_of_the_sky_at_sunrise,_Sanur,_Bali,_Indonesia.jpg |
| `dusk.webp` | Evening azkar card | Blue Mosque In Dawn (cropped; the source's corner watermark is cut off) | Nithi Ruangpisit | CC BY 3.0 (attribution required) | https://commons.wikimedia.org/wiki/File:Blue_Mosque_In_Dawn_(122678105).jpeg |
| `haramain.webp` | Haramain imams' week card | Medium shot of the Green Dome at The Prophet's Mosque (Al Masjid-e-Nabawi) | TheHadiRahim | CC0 1.0 | https://commons.wikimedia.org/wiki/File:Medium_shot_of_the_Green_Dome_at_The_Prophet%27s_Mosque_(Al_Masjid-e-Nabawi).jpg |
| `ayah.webp` | Verse-of-the-day card | Doha West Bay Jamia Mosque Interior Dome 1 (cropped) | Zairon | CC BY 4.0 (attribution required) | https://commons.wikimedia.org/wiki/File:Doha_West_Bay_Jamia_Mosque_Interior_Dome_1.jpg |
| `ramadan.webp` | Ramadan banner | Lanterns Illuminated (cropped) | Basmala Ahmed Abd0 | CC0 1.0 | https://commons.wikimedia.org/wiki/File:Lanterns_Illuminated.jpg |
| `night.webp` | Last-ten-nights banner | Stars and Milky Way over Åbyfjorden 2 (cropped) | W.carter | CC0 1.0 | https://commons.wikimedia.org/wiki/File:Stars_and_Milky_Way_over_%C3%85byfjorden_2.jpg |
| `eid.webp` | Eid al-Fitr banner | Crescent moon 2025 (re-framed on a wider dark canvas; the original background is a flat dark sky) | gjdonatiello | CC0 1.0 | https://commons.wikimedia.org/wiki/File:Crescent_moon_2025.jpg |
| `dunes.webp` | Banners of the first ten of Dhul-Hijjah, the Day of Arafah and Eid al-Adha | Muscat desert sunset (Unsplash) - originally https://unsplash.com/photos/12IHVEFRacQ | Giorgio Parravicini | CC0 1.0 | https://commons.wikimedia.org/wiki/File:Muscat_desert_sunset_(Unsplash).jpg |

On the four seasonal banners (`ramadan`, `night`, `eid`, `dunes`) the picture is shown under a tint in the season's colours with ornaments drawn over it (see `lib/core/widgets/seasonal_banner.dart`); the files themselves are unchanged.

CC0 files need no credit; they are listed anyway. The two CC BY files
(`dusk.webp`, `ayah.webp`) must keep their credit - the in-app list does.

To swap a photograph: put the new WebP (about 900x450, <= 90 KB) next to the
old one, update this table and `kPhotoCredits`, and run `flutter test
test/photo_card_test.dart`.
