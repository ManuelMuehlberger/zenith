import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/features/running/break_face.dart';
import 'package:zenith/features/running/keep_awake.dart';
import 'package:zenith/features/running/running_workout_page.dart';
import 'package:zenith/features/running/value_panel.dart';

import '../../helpers/redesign_checks.dart';
import 'running_harness.dart';

const _longName = 'Single arm cable lateral raise with a very long name indeed';

void main() {
  testWidgets('logs a whole workout with one tap per set', (tester) async {
    final page = await Running.pump(tester);
    var taps = 0;
    while (page.workout.exercises.any((e) => !e.isDone)) {
      await tester.tap(find.textContaining('Log set'));
      await tester.pumpAndSettle();
      page.stores.session.skipRest();
      await tester.pumpAndSettle();
      taps++;
      expect(taps, lessThan(20));
    }

    expect(taps, 8);
    expect(find.text('All sets done'), findsOneWidget);
    expect(find.text('Finish workout'), findsOneWidget);
  });

  testWidgets('the store follows the exercise that settled in the card', (
    tester,
  ) async {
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

  testWidgets('has no rest while the rest timer is off', (tester) async {
    await Running.pump(
      tester,
      resting: true,
      prepare: (stores) =>
          stores.profile.save(const Profile(name: 'Alex', restTimer: false)),
    );

    expect(find.byType(RestClock), findsNothing);
    expect(find.text('Log set 2'), findsOneWidget);
  });

  testWidgets('says once that the rest is over', (tester) async {
    final page = await Running.pump(tester, resting: true);
    tester.takeAnnouncements();

    await page.pass(const Duration(seconds: 71));
    expect(tester.takeAnnouncements(), isEmpty);
    await page.pass(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    expect(tester.takeAnnouncements().single.message, 'Rest is over');
  });

  testWidgets('back closes the sheet before it leaves the page', (
    tester,
  ) async {
    await Running.pump(tester);
    await tester.tap(find.bySemanticsLabel('Reps'));
    await tester.pumpAndSettle();
    expect(find.byType(ValuePanel), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.byType(ValuePanel), findsNothing);
    expect(find.byType(RunningWorkoutPage), findsOneWidget);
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
    expect(find.text('Log set 2'), findsOneWidget);

    // With large text the card scrolls inside first.
    for (var i = 0; i < 8 && page.openName != _longName; i++) {
      await page.roll(-150);
      expect(tester.takeException(), isNull);
    }
    expect(page.openName, _longName);
  });

  testWidgets('fits a phone of 320 by 568, button and all', (tester) async {
    await Running.pump(tester, size: const Size(320, 568));

    expect(tester.takeException(), isNull);
    expect(tester.getBottomLeft(find.text('Log set 2')).dy, lessThan(568));
    expect(
      tester.getBottomLeft(find.textContaining('Last time')).dy,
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

  testWidgets('the sheet of a value stays below the card', (tester) async {
    await Running.pump(tester, size: const Size(320, 568));

    await tester.tap(find.bySemanticsLabel('Reps'));
    await tester.pumpAndSettle();

    expect(
      tester.getTopLeft(find.byType(ValuePanel)).dy,
      greaterThanOrEqualTo(
        tester.getBottomLeft(find.textContaining('Log set')).dy,
      ),
    );
  });
}
