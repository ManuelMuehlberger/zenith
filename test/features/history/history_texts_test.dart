import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/features/history/history_texts.dart';

void main() {
  final today = DateTime(2027, 1, 5);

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
