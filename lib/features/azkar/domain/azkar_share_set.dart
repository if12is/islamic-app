import 'azkar_share_copy.dart';

/// One dhikr or dua that can go onto a shared card.
///
/// [id] is stable across releases (`hisn:<chapter>:<item>`, `quran:<surah>:<ayah>`,
/// `sunnah:<slug>`, `default:<period>:<n>`), so a saved selection can be read
/// back; [text] is final Arabic, ready to draw; [reference] is the line printed
/// under it («صحيح مسلم ٢٧٢٠», «القصص ٢٤»).
class ShareableZikr {
  const ShareableZikr({
    required this.id,
    required this.text,
    this.count = 1,
    this.reference = '',
  });

  final String id;
  final String text;
  final int count;
  final String reference;

  @override
  bool operator ==(Object other) =>
      other is ShareableZikr &&
      other.id == id &&
      other.text == text &&
      other.count == count &&
      other.reference == reference;

  @override
  int get hashCode => Object.hash(id, text, count, reference);
}

/// What a card carries: a title, the lines in order, and — when it is the
/// morning or evening set — which of the two it is.
class AzkarShareSet {
  const AzkarShareSet({required this.title, required this.items, this.period});

  /// The built-in morning or evening set, exactly as the first release shared it.
  factory AzkarShareSet.period(AzkarSharePeriod period) {
    final lines = AzkarShareCopy.lines(period);
    return AzkarShareSet(
      title: AzkarShareCopy.title(period),
      period: period,
      items: [
        for (var i = 0; i < lines.length; i++)
          ShareableZikr(
            id: defaultId(period, i + 1),
            text: lines[i].text,
            count: lines[i].count,
            reference: _defaultReferences[i],
          ),
      ],
    );
  }

  final String title;
  final List<ShareableZikr> items;
  final AzkarSharePeriod? period;

  /// The id of the nth line (1-based) of a built-in set.
  static String defaultId(AzkarSharePeriod period, int n) =>
      'default:${period.name}:$n';

  /// Ayat al-Kursi, the three Quls, sayyid al-istighfar, then the two
  /// «اللهم إني أصبحت/أمسيت» lines — the order of [AzkarShareCopy].
  static const List<String> _defaultReferences = [
    'سورة البقرة ٢٥٥',
    'سورة الإخلاص',
    'سورة الفلق',
    'سورة الناس',
    'صحيح البخاري ٦٣٠٦',
    'رواه أبو داود',
    'رواه أبو داود',
  ];
}
