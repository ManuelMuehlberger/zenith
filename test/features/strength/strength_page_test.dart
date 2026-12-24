import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/features/strength/exercise_progress_page.dart';
import 'package:zenith/features/strength/lift_row.dart';
import 'package:zenith/features/strength/strength_page.dart';
import 'package:zenith/ui/charts.dart';

import '../../helpers/redesign_checks.dart';
import 'strength_harness.dart';

List<LiftRow> _rows(WidgetTester tester) =>
    tester.widgetList<LiftRow>(find.byType(LiftRow)).toList();

void main() {
  testWidgets('opens with the muscle of the route and filters by chip', (
    tester,
  ) async {
    await pumpPage(tester, const StrengthPage(muscle: Muscle.quads));
    expect(find.text('Quads, in 7 days'), findsOneWidget);
    expect(_rows(tester).map((r) => r.name), ['Front squat', 'Leg press']);

    await tapLabel(tester, 'All');
    expect(find.text('All exercises, in 7 days'), findsOneWidget);
    expect(_rows(tester), hasLength(12));
  });

  testWidgets('opens an exercise from its row', (tester) async {
    await pumpPage(tester, const StrengthPage());

    await tapLabel(tester, RegExp(r'^Bench press, \d'));

    expect(find.byType(ExerciseProgressPage), findsOneWidget);
  });

  testWidgets('split, picks a line with one tap and opens with two', (
    tester,
  ) async {
    await pumpPage(tester, const StrengthPage());
    await tapLabel(tester, 'Split');
    expect(_rows(tester).where((r) => r.arrow), hasLength(1));

    await tapLabel(tester, RegExp(r'^Bench press, \d'));
    expect(find.byType(ExerciseProgressPage), findsNothing);
    expect(find.text('Bench press, in 7 days'), findsOneWidget);
    expect(_rows(tester).singleWhere((r) => r.chosen!).name, 'Bench press');

    await tapLabel(tester, RegExp(r'^Bench press, \d'));
    expect(find.byType(ExerciseProgressPage), findsOneWidget);
  });

  testWidgets('keeps the timeframe it shares with the other pages', (
    tester,
  ) async {
    await pumpPage(tester, const StrengthPage());

    await tapLabel(tester, 'Timeframe, now 7 days. Change it');
    await tapLabel(tester, '6 months');

    expect(find.text('All exercises, in 6 months'), findsOneWidget);
  });

  testWidgets('has words for a muscle without data', (tester) async {
    await pumpPage(tester, const StrengthPage(muscle: Muscle.glutes));

    expect(find.text('No glutes exercises yet'), findsOneWidget);
    expect(find.byType(ZLine), findsNothing);
  });

  testWidgets('has words without any workout', (tester) async {
    await pumpPage(
      tester,
      const StrengthPage(),
      stores: sampleStores(SampleVariant.empty),
    );

    expect(find.text('Repeat an exercise first'), findsOneWidget);
    expect(find.byType(ZLine), findsNothing);
  });

  testWidgets('has large enough, named targets', (tester) async {
    await pumpPage(tester, const StrengthPage());
    await tapLabel(tester, 'Split');

    await expectAccessibleTargets(tester);
  });

  for (final (size, scale) in [
    (const Size(360, 780), 2.0),
    (const Size(320, 568), 1.0),
  ]) {
    testWidgets('fits ${size.width} wide at $scale text', (tester) async {
      await pumpPage(
        tester,
        const StrengthPage(),
        size: size,
        textScale: scale,
        pounds: true,
      );
      expect(tester.takeException(), isNull);
      for (var i = 0; i < 10; i++) {
        await tester.drag(find.byType(ListView), const Offset(0, -500));
        await tester.pump();
        expect(tester.takeException(), isNull);
      }
    });
  }

  testWidgets('shows the end state with reduced motion', (tester) async {
    await expectStillWhenCalm(
      tester,
      const StrengthPage(),
      stores: sampleStores(),
    );
  });
}
