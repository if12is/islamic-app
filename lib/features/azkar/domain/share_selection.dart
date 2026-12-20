import 'azkar_share_set.dart';

/// An ordered list of dua ids the reader has picked for one card.
///
/// Pure value logic, so the rules the screen relies on — no duplicates, order
/// that survives a drag, a way back to the default — are unit-tested without
/// a widget. Ids that no longer resolve are dropped by the caller, never kept.
class ShareSelection {
  const ShareSelection(this.ids);

  const ShareSelection.empty() : ids = const [];

  final List<String> ids;

  int get length => ids.length;
  bool get isEmpty => ids.isEmpty;
  bool contains(String id) => ids.contains(id);

  /// Appends [id] unless it is already there.
  ShareSelection add(String id) {
    if (contains(id)) {
      return this;
    }
    return ShareSelection([...ids, id]);
  }

  ShareSelection remove(String id) => ShareSelection([
    for (final item in ids)
      if (item != id) item,
  ]);

  /// Adds the id when it is absent and removes it when present.
  ShareSelection toggle(String id) => contains(id) ? remove(id) : add(id);

  /// Moves one entry, with the same `newIndex` convention as
  /// `ReorderableListView.onReorder` (the index *before* the removal).
  ShareSelection reorder(int oldIndex, int newIndex) =>
      move(oldIndex, newIndex > oldIndex ? newIndex - 1 : newIndex);

  /// Moves one entry to [target], the index it ends up at (the convention of
  /// `ReorderableListView.onReorderItem`).
  ShareSelection move(int oldIndex, int target) {
    if (oldIndex < 0 || oldIndex >= ids.length) {
      return this;
    }
    final end = target.clamp(0, ids.length - 1);
    if (end == oldIndex) {
      return this;
    }
    final next = [...ids];
    final moved = next.removeAt(oldIndex);
    next.insert(end, moved);
    return ShareSelection(next);
  }

  /// Whether this is the same list, in the same order, as [other].
  bool sameAs(ShareSelection other) {
    if (other.ids.length != ids.length) {
      return false;
    }
    for (var i = 0; i < ids.length; i++) {
      if (ids[i] != other.ids[i]) {
        return false;
      }
    }
    return true;
  }
}

/// How much the card can carry before the type gets small.
///
/// The card shrinks its column to fit, so a long list is never cut off — it is
/// just smaller. The built-in morning set (about 1,900 characters with its
/// vowel marks) is the size it was designed around; well past that the writing
/// stops being comfortable to read on a phone, and the reader is told so.
class ShareLength {
  ShareLength._();

  /// Roughly 30% more than the built-in set.
  static const int comfortableCharacters = 2500;
  static const int comfortableItems = 9;

  /// Characters the card spends on one line besides its text (count, rule,
  /// reference).
  static const int perItemOverhead = 36;

  static int weight(Iterable<ShareableZikr> items) {
    var total = 0;
    for (final item in items) {
      total += item.text.length + item.reference.length + perItemOverhead;
    }
    return total;
  }

  static bool tooLong(Iterable<ShareableZikr> items) =>
      items.length > comfortableItems || weight(items) > comfortableCharacters;
}
