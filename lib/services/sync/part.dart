import 'stamp.dart';

/// One version of the smallest thing that is changed as a whole, such as the
/// name of a plan, or an exercise of a workout with its sets.
// policy: allow-public-api what the book of a phone holds.
final class Part {
  const Part(this.stamp, this.value, {this.over});

  /// See [Stamp].
  final String stamp;

  /// Canonical JSON, or null once it is gone.
  final String? value;

  /// The version of another phone that this one replaced knowingly. It tells
  /// that phone that its version was seen, and not lost.
  final String? over;

  bool get isGone => value == null;

  /// Whether this version counts and not [other]. With equal stamps, which only
  /// a copied phone can make, both phones have to choose the same one.
  bool wins(Part other) {
    final byStamp = stamp.compareTo(other.stamp);
    if (byStamp != 0) return byStamp > 0;
    if (isGone != other.isGone) return other.isGone;
    final byValue = (value ?? '').compareTo(other.value ?? '');
    if (byValue != 0) return byValue > 0;
    return (over ?? '').compareTo(other.over ?? '') > 0;
  }

  @override
  bool operator ==(Object other) =>
      other is Part &&
      other.stamp == stamp &&
      other.value == value &&
      other.over == over;

  @override
  int get hashCode => Object.hash(stamp, value, over);

  @override
  String toString() => '$stamp $value${over == null ? '' : ' over $over'}';
}

/// All parts of a person by their key.
// policy: allow-public-api what the sync joins.
typedef Book = Map<String, Part>;

/// What joining another book changes in one's own.
// policy: allow-public-api the result of [join].
typedef Joined = ({Book changes, Set<String> lost});

/// Takes the later version of every part. The order of joining does not matter,
/// and joining twice changes nothing.
///
/// [Joined.lost] names the parts written by one of the [own] phones that are
/// replaced by somebody who had not seen them.
// policy: allow-public-api the only way in which books meet.
Joined join(Book book, Book other, {required Set<String> own}) {
  final changes = <String, Part>{};
  final lost = <String>{};
  for (final MapEntry(:key, value: theirs) in other.entries) {
    final mine = book[key];
    if (mine != null && !theirs.wins(mine)) continue;
    changes[key] = theirs;
    if (mine != null &&
        own.contains(Stamp.writerOf(mine.stamp)) &&
        mine.value != theirs.value &&
        theirs.over != mine.stamp) {
      lost.add(key);
    }
  }
  return (changes: changes, lost: lost);
}

/// The latest stamp in [book], or [than] if that is later.
// policy: allow-public-api keeps the clock ahead of what was seen.
String? latestStamp(Book book, String? than) {
  var latest = than;
  for (final part in book.values) {
    if (latest == null || part.stamp.compareTo(latest) > 0) latest = part.stamp;
  }
  return latest;
}
