import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/still_on.dart';

DateTime _at(int hour, [int minute = 0, int second = 0]) =>
    DateTime(2026, 12, 22, hour, minute, second);

void main() {
  test('is quiet from exactly 60 minutes after the last set', () {
    final since = quietSince(startedAt: _at(18), lastLoggedAt: _at(19, 4));

    expect(since, _at(19, 4));
    expect(isQuiet(since, _at(20, 3, 59)), isFalse);
    expect(isQuiet(since, _at(20, 4)), isTrue);
  });

  test('counts from the start while nothing is logged', () {
    expect(quietSince(startedAt: _at(18)), _at(18));
  });

  test('counts across midnight', () {
    final since = quietSince(startedAt: _at(22), lastLoggedAt: _at(23, 30));
    final next = DateTime(2026, 12, 23, 0, 30);

    expect(isQuiet(since, next), isTrue);
    expect(lastSetSentence(since, next), contains('yesterday at 23:30'));
  });

  test('is not quiet after the clock was moved back', () {
    expect(isQuiet(_at(19), _at(12)), isFalse);
  });

  test('a running cardio clock is training for 3 hours', () {
    final since = quietSince(
      startedAt: _at(10),
      lastLoggedAt: _at(10, 10),
      clockSince: _at(10, 15),
    );

    expect(since, _at(13, 15));
    expect(isQuiet(since, _at(14, 14)), isFalse);
    expect(isQuiet(since, _at(14, 15)), isTrue);
  });

  test('"Keep going" starts a new quiet time, a later set another', () {
    expect(
      quietSince(startedAt: _at(18), lastLoggedAt: _at(19), keptAt: _at(21)),
      _at(21),
    );
    expect(
      quietSince(startedAt: _at(18), lastLoggedAt: _at(22), keptAt: _at(21)),
      _at(22),
    );
  });

  test('ends a workout with its last set, within 1 to 300 minutes', () {
    expect(minutesToLastSet(_at(18), _at(18, 57, 1)), 58);
    expect(minutesToLastSet(_at(18), _at(18)), 1);
    expect(minutesToLastSet(_at(8), _at(18)), 300);
  });

  test('names the day of the last set', () {
    final now = _at(20);

    expect(
      lastSetSentence(_at(19, 4), now),
      'You logged the last set at 19:04.',
    );
    expect(
      lastSetSentence(DateTime(2026, 12, 19, 19, 4), now),
      'You logged the last set on Sat 19 Dec at 19:04.',
    );
    expect(lastSetSentence(null, now), 'Nothing logged yet.');
  });

  test('brings the notification to the phone', () {
    final json = LiveReminder.of('Push day', lastLoggedAt: _at(19, 4)).toJson();

    expect(json['title'], 'Push day is still running');
    expect(json['logged'], 'Last set at {time}. Finish it or keep going.');
    expect(json['none'], 'Nothing logged yet.');
    expect(json['last'], _at(19, 4).millisecondsSinceEpoch);
    expect(json['kept'], isNull);
    expect(json['quiet'], 3600000);
    expect(json['cardio'], 10800000);
  });
}
