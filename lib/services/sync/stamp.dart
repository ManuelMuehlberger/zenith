/// When something was changed and by which phone, as a text that sorts:
/// milliseconds since 1970 in UTC, a counter, and the writer.
///
/// A new stamp is later than every one the phone has seen, whatever its clock
/// says. So what was seen can always be changed.
// policy: allow-public-api the time of the sync.
abstract final class Stamp {
  static const _timeLength = 9;
  static const _counterLength = 4;
  static const _mostCounter = 36 * 36 * 36 * 36 - 1;

  /// The year 3000. A clock beyond it, or before 1970, is not believed.
  static const _mostTime = 32503680000000;

  static final _form = RegExp(r'^[0-9a-z]{9}-[0-9a-z]{4}-[0-9a-z]{16}$');
  static final _writerForm = RegExp(r'^[0-9a-z]{16}$');

  static bool isValid(String text) =>
      _form.hasMatch(text) &&
      int.parse(text.substring(0, _timeLength), radix: 36) <= _mostTime;

  static bool isWriter(String text) => _writerForm.hasMatch(text);

  static String writerOf(String stamp) =>
      stamp.substring(_timeLength + _counterLength + 2);

  /// The part that says when, which names of files are sorted by.
  static String timeOf(String stamp) =>
      stamp.substring(0, _timeLength + 1 + _counterLength);

  /// The clock of the phone in a stamp, or in what [timeOf] returns.
  static DateTime dateOf(String stamp) => DateTime.fromMillisecondsSinceEpoch(
    int.parse(stamp.substring(0, _timeLength), radix: 36),
    isUtc: true,
  );

  /// The next stamp of [writer] after [last], the latest one it has seen.
  static String next({
    required DateTime now,
    required String writer,
    String? last,
  }) {
    final clock = now.millisecondsSinceEpoch.clamp(0, _mostTime);
    if (last == null) return _join(clock, 0, writer);
    final time = int.parse(last.substring(0, _timeLength), radix: 36);
    if (clock > time) return _join(clock, 0, writer);
    final counter = int.parse(
      last.substring(_timeLength + 1, _timeLength + 1 + _counterLength),
      radix: 36,
    );
    return counter < _mostCounter
        ? _join(time, counter + 1, writer)
        : _join(time + 1, 0, writer);
  }

  static String _join(int time, int counter, String writer) => [
    time.toRadixString(36).padLeft(_timeLength, '0'),
    counter.toRadixString(36).padLeft(_counterLength, '0'),
    writer,
  ].join('-');
}
