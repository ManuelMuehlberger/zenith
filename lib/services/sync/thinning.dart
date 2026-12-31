import 'sync_store.dart';

/// How long the files of a phone stay in the place. A day is one on which it
/// sent something, whatever date that was. So the clock can be wrong by a
/// thousand years, and the files of a phone that nobody uses do not get older.
// policy: allow-public-api what of the past can be looked at.
final class Keeping {
  const Keeping({
    this.all = 7,
    this.daily = 30,
    this.monthly = 24 * month,
    this.last = 10,
  });

  /// So many days all files stay, then the last of each day, then the last of
  /// each month.
  final int all;
  final int daily;
  final int monthly;

  /// So many stay always.
  final int last;

  static const month = 30;

  /// Which of [files] can go, the oldest first. These are the ones that this
  /// phone sent under its present id and read back. [verified] is the last of
  /// them, and holds all that is in the others but for the versions that lost.
  List<SyncFile> spare(
    Iterable<SyncFile> files, {
    required int today,
    required String verified,
  }) {
    final byAge = files.toList()
      ..sort((a, b) {
        final byDay = b.day.compareTo(a.day);
        return byDay != 0 ? byDay : b.name.compareTo(a.name);
      });
    final spans = <Object>{};
    final spare = <SyncFile>[];
    for (final (index, file) in byAge.indexed) {
      final age = today - file.day;
      // Those that follow are older, so the first of a span is its last file.
      final isKept =
          index < last ||
          file.name == verified ||
          age < all ||
          file.holdsLost && age < monthly ||
          age < daily && spans.add('day ${file.day}') ||
          age >= daily &&
              age < monthly &&
              spans.add('month ${file.day ~/ month}');
      if (!isKept) spare.add(file);
    }
    return spare.reversed.toList();
  }
}
