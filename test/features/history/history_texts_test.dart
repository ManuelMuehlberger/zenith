import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/features/history/history_texts.dart';

void main() {
  final today = DateTime(2027, 1, 5);

  test('names a year only when it is past', () {
    expect(monthTitle(DateTime(2027), today), 'January');
    expect(monthTitle(DateTime(2026, 12), today), 'December 2026');
    expect(
      calendarDayText(DateTime(2026, 12, 2), today),
      'Wed 2 December 2026',
    );
    expect(longDayText(DateTime(2027, 1, 4), today), 'Monday 4 January');
  });

  test('writes times and short dates', () {
    expect(timeOfDayText(DateTime(2027, 1, 4, 7, 5)), '07:05');
    expect(dateText(DateTime(2027, 1, 4), today), '4 Jan');
    expect(dateText(DateTime(2026, 12, 9), today), '9 Dec 2026');
  });

  test('writes a week within and across months and years', () {
    final later = DateTime(2026, 12, 22);
    expect(weekSpanText(DateTime(2026, 12, 7), later), '7 to 13 Dec');
    expect(weekSpanText(DateTime(2026, 11, 30), later), '30 Nov to 6 Dec');
    expect(weekSpanText(DateTime(2026, 12, 28), today), '28 Dec 2026 to 3 Jan');
  });

  test('has a word for each of the five moods', () {
    expect(moodWords, hasLength(5));
  });
}
