import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/cover_spec.dart';
import 'package:zenith/ui/cover.dart';
import 'package:zenith/ui/day_covers.dart';

import '../helpers/progress_fixtures.dart';
import '../helpers/redesign_checks.dart';

void main() {
  final day = [
    for (final (i, name) in ['Push day', 'Pull day', 'Legs'].indexed)
      timeOf(DateTime(2026, 12, 9, 7 + i), const {}, id: '$i', name: name),
  ];

  test('names a day in the order of its workouts', () {
    final order = inDayOrder(day.reversed);
    expect(dayNames(order.sublist(0, 1)), 'Push day');
    expect(dayNames(order.sublist(0, 2)), 'Push day and Pull day');
    expect(dayNames(order), 'Push day, Pull day and Legs');
  });

  testWidgets('shows the first two covers of three', (tester) async {
    await pumpZ(
      tester,
      Center(
        child: DayCovers(
          [for (final workout in day) workout.cover],
          size: 40,
          ground: const Color(0xFFFFFFFF),
        ),
      ),
    );

    final covers = find.byType(WorkoutCover);
    expect(covers, findsNWidgets(2));
    final box = tester.getRect(find.byType(DayCovers));
    expect(tester.getRect(covers.first).topRight, box.topRight);
    expect(tester.getSize(covers.first), const Size(26, 26));
    expect(tester.getRect(covers.last).bottomLeft, box.bottomLeft);
    expect(tester.getSize(covers.last), const Size(28, 28));
  });
}
