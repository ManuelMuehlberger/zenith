import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/features/history/workout_time_page.dart';
import 'package:zenith/ui/charts.dart';
import 'package:zenith/ui/surfaces.dart';

import '../../helpers/redesign_checks.dart';
import 'history_harness.dart';

Future<void> _pump(WidgetTester tester, [SampleStores? stores]) async {
  await pumpZ(
    tester,
    const WorkoutTimePage(),
    stores: stores ?? sampleStores(),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows the last three months and the names', (tester) async {
    await _pump(tester);

    expect(find.text('Last 3 months'), findsOneWidget);
    expect(find.text('54'), findsOneWidget);
    expect(find.byType(ZRow), findsNWidgets(3));
    expect(find.text('Now'), findsOneWidget);
    expect(find.text('3 months'), findsNothing);
  });

  testWidgets('a bar picks its week and the button goes back', (tester) async {
    await _pump(tester);
    final bars = tester.getRect(find.byType(ZBars));

    await tester.tapAt(bars.centerRight - const Offset(5, 0));
    await tester.pumpAndSettle();

    expect(find.text('This week'), findsOneWidget);
    expect(find.text('1 workout, 56 min'), findsOneWidget);
    expect(find.text('56'), findsOneWidget);
    await tester.tap(find.text('3 months'));
    await tester.pumpAndSettle();
    expect(find.text('Last 3 months'), findsOneWidget);
  });

  testWidgets('names an earlier week by its days', (tester) async {
    await _pump(tester);
    final bars = tester.getRect(find.byType(ZBars));

    await tester.tapAt(bars.centerRight - Offset(bars.width * 1.5 / 13, 0));
    await tester.pumpAndSettle();

    expect(find.text('14 to 20 Dec'), findsOneWidget);
  });

  testWidgets('has no names without workouts', (tester) async {
    await _pump(tester, sampleStores(SampleVariant.empty));

    expect(find.byType(ZRow), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('has accessible targets', (tester) async {
    await _pump(tester);
    await expectAccessibleTargets(tester);
  });

  testWidgets('fits large text on a narrow screen', (tester) async {
    await expectFitsLargeText(
      tester,
      const WorkoutTimePage(),
      stores: sampleStores(),
    );
  });

  testWidgets('is still with reduced motion', (tester) async {
    await expectStillWhenCalm(
      tester,
      const WorkoutTimePage(),
      stores: sampleStores(),
    );
  });
}
