import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/domain/wording.dart';
import 'package:zenith/ui/lift_row.dart';
import 'package:zenith/features/strength/strength_list.dart';

import '../../helpers/redesign_checks.dart';
import 'strength_harness.dart';

void main() {
  testWidgets('lists estimates and gains and marks the chosen one', (
    tester,
  ) async {
    final taps = <String>[];
    await pumpZ(
      tester,
      StrengthList(
        exercises: [
          strength('a', percent: 20),
          strength('b'),
          strength('c', percent: null),
          // 50 to 50.4 kg, both written 50.
          strength('d', percent: 0.8),
        ],
        unit: WeightUnit.kg,
        frame: Timeframe.weeks4,
        today: today,
        picked: 'b',
        onTap: taps.add,
      ),
    );

    expect(find.text('50 to 60 kg'), findsOneWidget);
    expect(find.text('+10 kg'), findsOneWidget);
    expect(find.text('50 kg'), findsNWidgets(2));
    expect(find.text('Same'), findsOneWidget);
    expect(find.textContaining('%'), findsNothing);
    expect(find.text('start'), findsOneWidget);
    final rows = tester.widgetList<LiftRow>(find.byType(LiftRow)).toList();
    expect(rows.map((r) => r.highlighted), [false, true, false, false]);
    expect(rows.map((r) => r.line), [false, false, false, true]);

    await tester.tap(find.text('a'));
    expect(taps, ['a']);
    expect(find.text(strengthMeasureText), findsOneWidget);
  });

  testWidgets('says when the body weight is part of it', (tester) async {
    await pumpZ(
      tester,
      StrengthList(
        exercises: [strength('a'), strength('b', withBody: true)],
        unit: WeightUnit.kg,
        frame: Timeframe.weeks4,
        today: today,
        picked: null,
        onTap: (_) {},
      ),
    );

    expect(
      find.text('$strengthMeasureText. $withBodyWeightText'),
      findsOneWidget,
    );
  });

  testWidgets('names the day of an exercise not done in the timeframe', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final exercise = strength('a', percent: 20);
    final last = exercise.points.last.date;
    final later = DateTime(last.year, last.month, last.day + 28);

    await pumpZ(
      tester,
      StrengthList(
        exercises: [exercise, strength('c', percent: null)],
        unit: WeightUnit.kg,
        frame: Timeframe.weeks4,
        today: later,
        picked: null,
        onTap: (_) {},
      ),
    );

    expect(find.text(dateText(last, later)), findsOneWidget);
    expect(find.text('+10 kg'), findsNothing);
    expect(find.text('start'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('last on ${monthDayText(last, later)}')),
      findsOneWidget,
    );
    semantics.dispose();
  });
}
