import 'dart:convert';

import 'canonical.dart';
import 'part.dart';
import 'part_key.dart';
import 'part_values.dart';
import 'phone_parts.dart';
import 'stamp.dart';
import 'sync_schema.dart';

/// What was changed on the phone since the last look, and what is there now.
// policy: allow-public-api the result of a [Comparison].
typedef Changes = ({Book parts, Map<String, String> shown});

/// What to do with what is gone from the tables.
// policy: allow-public-api what the brake is answered with.
enum Deletions {
  /// They are gone on all phones.
  write,

  /// They stay in the book, and come back when it is shown.
  restore,

  /// They stay in the book, and are found again the next time.
  wait,
}

/// Finds what was changed on the phone by comparing its tables with what was
/// last [shown] there. So every writer is seen, also one that nobody thought of.
// policy: allow-public-api how changes get into the book.
final class Comparison {
  Comparison({
    required this.book,
    required this.shown,
    required this.phone,
    required this.stamp,
    this.deletions = Deletions.write,
    this.held = const {},
  });

  final Book book;

  /// Canonical text by key, as it was in the tables. For an order it is the
  /// list that the rows were put in.
  final Map<String, String> shown;
  final PhoneParts phone;

  /// The time of the change, one for all that is found at once.
  final String stamp;

  final Deletions deletions;

  /// Workouts and plans that lost so much that a person is asked, or has said
  /// that it should come back. Their entries are treated like deleted rows.
  final Set<String> held;

  final _changes = <String, Part>{};
  final _touched = <String>{};
  final _nowShown = <String, String>{};

  Changes find() {
    _nowShown.addAll(phone.parts);
    phone.parts.forEach(_findChanged);
    shown.forEach(_findGone);
    phone.orders.forEach(_findOrder);
    // A change after it was deleted elsewhere brings all of it back.
    for (final root in _touched) {
      if (phone.isAlive(root)) _write(lifeOf(root), 'true');
    }
    phone.bundled.forEach(_noteBundled);
    return (parts: _changes, shown: _nowShown);
  }

  bool _isInBook(String key, String? value) {
    final part = book[key];
    return part == null ? value == null : knownOf(key, part.value) == value;
  }

  void _findChanged(String key, String value) {
    if (shown[key] == value || _isInBook(key, value)) return;
    if (_isHeld(key)) {
      if (deletions == Deletions.wait) _nowShown[key] = shown[key]!;
      return;
    }
    _write(key, value);
    _touchRootOf(key, value);
  }

  /// What is new in a held one is no loss.
  bool _isHeld(String key) =>
      kindOf(key) == entryKind &&
      held.isNotEmpty &&
      shown.containsKey(key) &&
      held.contains(_ownerOf(shown[key]!));

  void _touchRootOf(String key, String value) {
    if (kindOf(key) == entryKind) {
      _touched.add(_ownerOf(value));
    } else if (_isRoot(key)) {
      _touched.add(rootOf(key));
    }
  }

  static String _ownerOf(String entry) =>
      (jsonDecode(entry) as Map<String, Object?>)['in']! as String;

  static bool _isRoot(String key) =>
      rootTables.any((table) => table.kind == kindOf(key));

  void _findGone(String key, String value) {
    if (phone.parts.containsKey(key)) return;
    if (kindOf(key) == orderKind) {
      // Rows of a list that is empty now can come back with an undo.
      _nowShown[key] = value;
      return;
    }
    final root = kindOf(key) == entryKind ? _ownerOf(value) : rootOf(key);
    if (phone.leftAlone.contains(root)) {
      _nowShown[key] = value;
      return;
    }
    if (kindOf(key) == entryKind || _isRoot(key) && key != lifeOf(root)) {
      // Without its plan or workout it is not gone on its own.
      if (!phone.isAlive(root) || _isHeld(key)) return _keepShown(key, value);
      if (_isInBook(key, null) || _hasSetsToCome(key, value)) return;
      _write(key, null);
      _touched.add(root);
      return;
    }
    // A phone without a profile was not set up yet.
    if (kindOf(key) == profileTable.kind) return;
    if (deletions != Deletions.write) return _keepShown(key, value);
    if (!_isInBook(key, null)) _write(key, null);
  }

  /// Whether an entry was [shown] without sets while the book has some, as
  /// after a mistake that is not put right yet. The app removes an entry that
  /// is saved without sets, but nobody removed these sets.
  bool _hasSetsToCome(String key, String shown) =>
      kindOf(key) == entryKind &&
      !_hasSets(shown) &&
      _hasSets(book[key]?.value);

  static bool _hasSets(String? entry) =>
      entry != null &&
      ((jsonDecode(entry) as Map<String, Object?>)['sets']! as List).isNotEmpty;

  void _keepShown(String key, String value) {
    if (deletions == Deletions.wait) _nowShown[key] = value;
  }

  void _findOrder(String list, List<String> ids) {
    final key = orderKey(list);
    final before = shown[key];
    final expected = arranged(before == null ? const [] : idsOf(before), ids);
    final now = canonical(ids);
    if (canonical(expected) == now) {
      // Rows that came or went, but nobody moved one.
      if (before != null) _nowShown[key] = before;
      return;
    }
    _nowShown[key] = now;
    if (_isInBook(key, now)) return;
    _write(key, now);
    if (list.startsWith('entries/')) {
      _touched.add(list.substring('entries/'.length));
    }
  }

  void _noteBundled(String key, String value) {
    if (!book.containsKey(key)) _changes[key] = Part(bundledStamp, value);
  }

  void _write(String key, String? value) {
    final before = book[key];
    _changes[key] = Part(
      stamp,
      withUnknown(key, value, before?.value),
      over: _overOf(key, before),
    );
  }

  /// The version of another phone that is replaced, if it was seen here.
  String? _overOf(String key, Part? before) {
    if (before == null) return null;
    if (Stamp.writerOf(before.stamp) == Stamp.writerOf(stamp)) {
      return before.over;
    }
    final wasShown = shown[key] == _shownAs(key, before);
    return wasShown ? before.stamp : null;
  }

  String? _shownAs(String key, Part part) =>
      kindOf(key) == orderKind ? part.value : knownOf(key, part.value);
}

/// Earlier than anything else, so that it never replaces something.
const bundledStamp = '000000000-0000-0000000000000000';
