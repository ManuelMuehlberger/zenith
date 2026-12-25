import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/mood.dart';
import 'package:zenith/features/mood/mood_layout.dart';

import '../../helpers/mood_history.dart';

MoodLayout _layout(List<(int, int)> rated, [Timeframe frame = Timeframe.all]) {
  final all = moodList(rated);
  return floatLayout(
    moodSpan(frame, all, first: all.first.at, today: moodToday),
    all,
    366,
  );
}

void main() {
  test('all columns fit the band, the better ones higher', () {
    final layout = _layout([
      for (var d = 700; d >= 0; d -= 2) (d, d > 350 ? 2 : 5),
    ]);

    for (final mouth in layout.mouths) {
      expect(mouth.x, inInclusiveRange(0, 366));
      expect(mouth.y, inInclusiveRange(moodTop, moodBottom));
    }
    expect(layout.columns.last.at.dy, lessThan(layout.columns.first.at.dy));
  });

  test('the brightest of a column lies on top', () {
    final layout = _layout([(0, 2), (0, 5)], Timeframe.days7);

    expect(layout.mouths[1].y, lessThan(layout.mouths[0].y));
    expect(layout.columns.single.at.dx, 183);
  });

  test('mouths outside the timeframe wait left of the card', () {
    final layout = _layout([(100, 3), (0, 3)], Timeframe.days7);

    expect(layout.mouths.first.opacity, 0);
    expect(layout.mouths.first.x, lessThan(0));
    expect(layout.mouths.last.opacity, 1);
  });

  test('finds the closest column, none without moods', () {
    final layout = _layout([(6, 3), (0, 3)], Timeframe.days7);

    expect(layout.near(0)!.bin.from, DateTime(2026, 12, 16));
    expect(layout.near(366)!.bin.from, DateTime(2026, 12, 22));
    expect(_layout([(100, 3)], Timeframe.days7).near(10), isNull);
  });

  test('a column after a long time without a mood says so', () {
    final weekly = [for (var ago = 700; ago >= 400; ago -= 7) (ago, 3)];
    final layout = _layout([
      ...weekly,
      for (var ago = 200; ago >= 0; ago -= 7) (ago, 4),
    ]);

    final after = layout.columns.where((column) => column.afterBreak);
    expect(after.single.bin.from, DateTime(2026, 6));
    expect(
      _layout([
        for (var ago = 700; ago >= 0; ago -= 7) (ago, 3),
      ]).columns.any((column) => column.afterBreak),
      isFalse,
    );
  });
}
