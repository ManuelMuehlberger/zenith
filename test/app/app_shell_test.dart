import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/app/app_shell.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/features/home/home_page.dart';
import 'package:zenith/features/insights/insights_page.dart';
import 'package:zenith/features/running/running_workout_page.dart';
import 'package:zenith/features/workouts/workouts_page.dart';
import 'package:zenith/ui/navigation.dart';
import 'package:zenith/ui/surfaces.dart';

import '../helpers/redesign_checks.dart';

void main() {
  testWidgets('the tabs switch pages', (tester) async {
    await pumpZ(tester, const AppShell(), stores: SampleStores());

    expect(find.byType(HomePage), findsOneWidget);
    expect(find.byType(ZRunningBar), findsNothing);

    await tester.tap(find.text('Workouts').last);
    await tester.pumpAndSettle();
    expect(find.byType(WorkoutsPage), findsOneWidget);

    await tester.tap(find.text('Insights').last);
    await tester.pumpAndSettle();
    expect(find.byType(InsightsPage), findsOneWidget);
  });

  testWidgets('a running workout shows its bar, which opens it', (
    tester,
  ) async {
    await pumpZ(
      tester,
      const AppShell(),
      stores: SampleStores(variant: SampleVariant.running),
    );

    expect(find.text('Set 2 of 3'), findsOneWidget);
    await tester.tap(find.byType(ZRunningBar));
    await tester.pumpAndSettle();

    expect(find.byType(RunningWorkoutPage), findsOneWidget);
  });

  testWidgets('a note floats above the bars', (tester) async {
    await pumpZ(
      tester,
      const AppShell(),
      stores: SampleStores(variant: SampleVariant.running),
    );

    showZNote(tester.element(find.byType(ZTabBar)), 'Saved');
    await tester.pumpAndSettle();

    expect(
      tester.getBottomLeft(find.text('Saved')).dy,
      lessThan(tester.getTopLeft(find.byType(ZRunningBar)).dy),
    );
    await tester.pump(const Duration(seconds: 4));
    expect(find.text('Saved'), findsNothing);
  });
}
