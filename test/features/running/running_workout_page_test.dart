import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/minimise_drag.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/features/running/keep_awake.dart';
import 'package:zenith/features/running/running_workout_page.dart';

import '../../helpers/redesign_checks.dart';
import 'running_harness.dart';

const _longName = 'Single arm cable lateral raise with a very long name indeed';

void main() {
  testWidgets('logs a whole workout with one tap per set', (tester) async {
    final page = await Running.pump(tester);
    var taps = 0;
    while (page.workout.exercises.any((e) => !e.isDone)) {
      final button = find.textContaining('Log set');
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
      taps++;
      expect(taps, lessThan(20));
    }

    expect(taps, 8);
    expect(find.text('Finish workout'), findsOneWidget);
    expect(find.text('Go'), findsNothing);
  });

  testWidgets('scrolls so that the exercise before stays visible', (
    tester,
  ) async {
    final page = await Running.pump(tester, size: const Size(390, 700));

    await page.tap('Log set 2');
    await page.tap('Log set 3');

    expect(page.openName, 'Incline dumbbell');
    final header = tester.getBottomLeft(find.text('Push day')).dy;
    final before = tester.getTopLeft(find.text('Overhead press')).dy;
    expect(before, greaterThan(header));
    expect(before, lessThan(header + 80));
  });

  testWidgets('opens another exercise with a tap', (tester) async {
    final page = await Running.pump(tester);

    await page.tap('Lateral raise');

    expect(page.openName, 'Lateral raise');
    expect(find.text('Log set 1'), findsOneWidget);
  });

  testWidgets('shows a note when the store fails', (tester) async {
    final page = await Running.pump(tester, variant: SampleVariant.failing);

    await page.tap('Log set 2');

    expect(find.text("Couldn't log the set"), findsOneWidget);
    expect(find.text('Log set 2'), findsOneWidget);
    await page.expireNotes();
  });

  testWidgets('has a way back when no workout is running', (tester) async {
    await Running.pump(tester, variant: SampleVariant.full);

    expect(find.text('No workout is running'), findsOneWidget);
    expect(find.bySemanticsLabel('Back'), findsOneWidget);
    expect(find.byType(KeepAwake), findsNothing);
  });

  testWidgets('keeps the screen on while a workout is running', (tester) async {
    await Running.pump(tester);

    expect(find.byType(KeepAwake), findsOneWidget);
  });

  testWidgets('has large enough, named targets', (tester) async {
    await Running.pump(tester);

    await expectAccessibleTargets(tester);
  });

  testWidgets('fits 200% text on 360 wide, also with long names', (
    tester,
  ) async {
    final page = await Running.pump(
      tester,
      size: const Size(360, 780),
      textScale: 2,
      prepare: (stores) async {
        final long = await stores.exercises.create(
          const OwnExerciseDraft(name: _longName, equipment: Equipment.cable),
        );
        await stores.session.addExercise(long);
      },
    );
    expect(tester.takeException(), isNull);

    await page.tap(_longName);
    expect(tester.takeException(), isNull);
    await page.tap('Overhead press');
    await page.tap('Log set 2');
    expect(tester.takeException(), isNull);
  });

  testWidgets('fits a small phone, with last time on its own line', (
    tester,
  ) async {
    await Running.pump(tester, size: const Size(320, 568));

    expect(tester.takeException(), isNull);
    expect(
      tester.getBottomLeft(find.text('Last time')).dy,
      lessThanOrEqualTo(tester.getTopLeft(find.text('kg')).dy),
    );
  });

  testWidgets('shows and logs pounds', (tester) async {
    final page = await Running.pump(tester, prepare: useLb);

    expect(find.text('lb'), findsOneWidget);
    await page.tap('Log set 2');

    // An untouched weight is not converted back and forth (UN1).
    expect(page.logged('Overhead press').last.kg, 40);
  });

  testWidgets('shows the end state with reduced motion', (tester) async {
    await expectStillWhenCalm(
      tester,
      const RunningWorkoutPage(),
      stores: SampleStores(variant: SampleVariant.running),
    );
  });

  testWidgets('is empty while it is left after the workout ended', (
    tester,
  ) async {
    final page = await Running.pump(tester);

    await page.stores.session.discard();
    await tester.pump();

    expect(find.byType(Text), findsNothing);
  });

  testWidgets('its list can pull the page down', (tester) async {
    await Running.pump(tester);

    final list = tester.widget<SingleChildScrollView>(
      find.byType(SingleChildScrollView).first,
    );

    expect(list.controller, isA<MinimiseScrollController>());
    expect(list.physics, isA<AlwaysScrollableScrollPhysics>());
  });
}
