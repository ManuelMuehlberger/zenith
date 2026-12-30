import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/features/insights/insights_texts.dart';

void main() {
  final today = DateTime(2026, 12, 22);

  test('names the days under covers', () {
    expect(coverDayText(today, today), 'Today');
    expect(coverDayText(DateTime(2026, 12, 21), today), 'Yesterday');
    expect(coverDayText(DateTime(2026, 12, 16), today), 'Wed 16');
  });

  test('names two muscles at most', () {
    expect(musclesText([]), '');
    expect(musclesText([Muscle.chest]), 'Chest');
    expect(musclesText([Muscle.chest, Muscle.back]), 'Chest, Back');
    expect(musclesText(Muscle.values.sublist(0, 5)), 'Chest, Back and 3 more');
  });

  test('a time without lifting is a pause', () {
    expect(onPauseText, 'On pause');
  });
}
