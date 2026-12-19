import 'azkar_share_copy.dart';

/// One item on a shared azkar/dua card.
///
/// The contract between the share renderer (which only draws) and the
/// picker / dua library (which decides what goes on the card).
class ShareableZikr {
  const ShareableZikr({
    required this.id,
    required this.text,
    this.count = 1,
    this.reference,
  });

  /// Stable id, e.g. `hisn:morning:3` or `dua:rizq:2`, so a saved selection
  /// survives app updates.
  final String id;

  /// Arabic text with tashkeel, exactly as it should be printed.
  final String text;

  /// How many times it is said (1 = no badge).
  final int count;

  /// Short source line, e.g. «رواه مسلم» or «البقرة ٢٠١».
  final String? reference;
}

/// What a share card shows: a title and one or more items.
class AzkarShareSet {
  const AzkarShareSet({
    required this.title,
    required this.items,
    this.period,
  });

  /// The built-in morning / evening set, as the app shipped it.
  factory AzkarShareSet.period(AzkarSharePeriod period) {
    final lines = AzkarShareCopy.lines(period);
    return AzkarShareSet(
      title: AzkarShareCopy.title(period),
      period: period,
      items: [
        for (var i = 0; i < lines.length; i++)
          ShareableZikr(
            id: 'default:${period.name}:$i',
            text: lines[i].text,
            count: lines[i].count,
          ),
      ],
    );
  }

  /// Card heading, e.g. «أذكار الصباح» or «دعاء للرزق».
  final String title;
  final List<ShareableZikr> items;

  /// Set when the card is a morning/evening set (drives default backgrounds).
  final AzkarSharePeriod? period;
}
