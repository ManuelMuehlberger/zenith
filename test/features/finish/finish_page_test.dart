import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/routes.dart';
import 'package:zenith/dev/sample_session_store.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/features/finish/finish_opening.dart';
import 'package:zenith/features/finish/finish_page.dart';
import 'package:zenith/features/finish/new_medal_view.dart';
import 'package:zenith/features/finish/results_card.dart';
import 'package:zenith/ui/medals.dart';

import '../../helpers/gold.dart';
import '../../helpers/medals.dart';
import '../../helpers/redesign_checks.dart';
import 'finish_harness.dart';
import 'keep_harness.dart';
import 'package:zenith/domain/plan.dart';

void main() {
  testWidgets('shows what was done', (tester) async {
    await Finishing.pump(tester);

    expect(find.text('Push day'), findsOneWidget);
    expect(find.text('Tuesday 22 December'), findsOneWidget);
    expect(find.text('New best'), findsOneWidget);
    expect(find.text('2 of 3'), findsOneWidget);
    expect(find.text('Change since 16 Dec'), findsOneWidget);
    expect(find.text('Body weight'), findsOneWidget);
    expect(find.text('Done'), findsOneWidget);
    expect(find.byType(FinishOpening), findsNothing);
  });

  testWidgets('the first workout has a medal and no comparisons', (
    tester,
  ) async {
    await Finishing.pump(
      tester,
      variant: SampleVariant.firstDay,
      prepare: (stores) async {
        await stores.session.start(stores.plans.plans.first);
        final exercise = stores.session.current!.exercises.first;
        await stores.session.logSet(exercise.id, exercise.sets.first.planned);
      },
    );

    expect(find.text('First workout'), findsOneWidget);
    expect(find.text('Well done'), findsOneWidget);
    expect(find.text('1 of 3'), findsOneWidget);
    expect(find.text('First time'), findsNothing);
    expect(find.textContaining('Change since'), findsNothing);

    await tester.tap(find.text('First workout'));
    await tester.pumpAndSettle();
    expect(find.byType(TurningMedal), findsOneWidget);
  });

  testWidgets('a workout of cardio only', (tester) async {
    await Finishing.pump(
      tester,
      variant: SampleVariant.full,
      prepare: cardioOnly,
    );

    expect(find.text('10:00, level 5'), findsOneWidget);
    expect(find.text('set'), findsOneWidget);
    expect(find.text('kg lifted'), findsNothing);
    expect(find.text('New best'), findsNothing);
  });

  testWidgets('Done saves once, also when tapped twice', (tester) async {
    final page = await Finishing.pump(tester);
    final before = page.stores.history.workouts.length;
    await page.tap('Good');
    await page.tap('Add a note');
    await tester.enterText(find.byType(TextField), ' Felt strong ');

    await tester.tap(find.text('Done'));
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    final workouts = page.stores.history.workouts;
    expect(workouts, hasLength(before + 1));
    expect(workouts.first.mood, 4);
    expect(workouts.first.note, 'Felt strong');
    expect(workouts.first.minutes, 19);
    expect(page.stores.session.current, isNull);
    expect(find.byType(FinishPage), findsNothing);
  });

  testWidgets('a failed save keeps everything and says so', (tester) async {
    final page = await Finishing.pump(tester, variant: SampleVariant.failing);
    await page.tap('Great');

    await page.tap('Done');

    expect(find.text("Couldn't save the workout"), findsOneWidget);
    expect(find.byType(FinishPage), findsOneWidget);
    expect(find.text('Great'), findsOneWidget);
    expect(page.stores.session.current, isNotNull);
    await page.expireNotes();
  });

  testWidgets('back asks whether the workout is done', (tester) async {
    final page = await Finishing.pump(tester);
    final sets = page.stores.session.current!.exercises
        .expand((e) => e.sets)
        .where((s) => s.logged != null)
        .length;

    for (final back in [
      () => page.tap('Back'),
      () async {
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
      },
      () async {
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
      },
    ]) {
      await back();
      expect(find.text('Is Push day done?'), findsOneWidget);
      expect(find.text('19 minutes, $sets sets'), findsOneWidget);
      // Closing it stays on the page.
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.text('Is Push day done?'), findsNothing);
      expect(find.byType(FinishPage), findsOneWidget);
    }
  });

  testWidgets('back puts an open keyboard away first', (tester) async {
    final page = await Finishing.pump(tester);
    await page.tap('Add a note');
    addTearDown(tester.view.resetViewInsets);
    await tester.showKeyboard(find.byType(TextField));
    tester.view.viewInsets = const FakeViewPadding(bottom: 320);
    await tester.pumpAndSettle();

    await page.tap('Back');
    expect(find.text('Is Push day done?'), findsNothing);
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Is Push day done?'), findsOneWidget);
  });

  testWidgets('back asks at once when the keyboard is already hidden', (
    tester,
  ) async {
    final page = await Finishing.pump(tester);
    await page.tap('Add a note');
    await tester.showKeyboard(find.byType(TextField));
    await tester.pumpAndSettle();
    bool focused() => tester
        .state<EditableTextState>(find.byType(EditableText))
        .widget
        .focusNode
        .hasFocus;
    expect(focused(), isTrue);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Is Push day done?'), findsOneWidget);

    // Closing the sheet does not bring the keyboard back.
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(focused(), isFalse);
  });

  testWidgets('"Save and close" saves as Done does', (tester) async {
    final page = await Finishing.pump(tester);
    final before = page.stores.history.workouts.length;
    await page.tap('Good');

    await page.tap('Back');
    await page.tap('Save and close');

    expect(page.stores.history.workouts, hasLength(before + 1));
    expect(page.stores.history.workouts.first.mood, 4);
    expect(page.stores.session.current, isNull);
    expect(find.byType(FinishPage), findsNothing);
  });

  testWidgets('discarding from back asks once more', (tester) async {
    final page = await Finishing.pump(tester);
    final before = page.stores.history.workouts.length;

    await page.tap('Back');
    await page.tap('Discard workout');
    expect(find.textContaining('logged set'), findsOneWidget);
    await page.tap('Keep going');
    expect(find.byType(FinishPage), findsOneWidget);
    expect(page.stores.session.current, isNotNull);

    await page.tap('Back');
    await page.tap('Discard workout');
    await page.tap('Discard workout');

    expect(page.stores.session.current, isNull);
    expect(page.stores.history.workouts, hasLength(before));
    expect(find.byType(FinishPage), findsNothing);
  });

  testWidgets('on the iPhone a swipe from the left edge asks too', (
    tester,
  ) async {
    await Finishing.pump(tester);

    await tester.flingFrom(const Offset(5, 500), const Offset(200, 0), 1000);
    await tester.pumpAndSettle();

    expect(find.text('Is Push day done?'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('back loses nothing and does not play again', (tester) async {
    final page = await Finishing.pump(tester);
    await page.tap('Workout time, 19 minutes, change');
    await page.tap('More');
    await page.tap('Save');
    await page.tap('Not great');
    await page.tap('Add a note');
    await tester.enterText(find.byType(TextField), 'Tired');
    await page.tap('Body weight, add');
    await page.tap('More');
    await page.tap('Save');

    await page.back();
    await page.open(settle: false);

    expect(find.byType(FinishOpening), findsNothing);
    expect(tester.hasRunningAnimations, isTrue, reason: 'only the page');
    await tester.pumpAndSettle();
    expect(
      find.bySemanticsLabel('Workout time, 20 minutes, change'),
      findsOneWidget,
    );
    expect(find.text('Not great'), findsOneWidget);
    expect(find.text('Tired'), findsOneWidget);
    expect(find.text('78.5 kg'), findsOneWidget);

    await page.tap('Done');
    final saved = page.stores.history.workouts.first;
    expect((saved.minutes, saved.mood, saved.note), (20, 2, 'Tired'));
  });

  testWidgets('opens with a given time, over one typed before', (tester) async {
    final page = await Finishing.pump(tester);
    await page.tap('Workout time, 19 minutes, change');
    await page.tap('More');
    await page.tap('Save');
    await page.back();

    unawaited(
      Routes.finishWorkout(
        tester.element(find.byKey(const Key('start'))),
        minutes: 12,
      ),
    );
    await tester.pumpAndSettle();
    await page.tap('Done');

    expect(page.stores.history.workouts.first.minutes, 12);
  });

  testWidgets('a turned screen or a sheet does not play it again', (
    tester,
  ) async {
    await Finishing.pump(tester, size: const Size(390, 844));

    tester.view.physicalSize = const Size(844, 390);
    await tester.pumpAndSettle();

    expect(find.byType(FinishOpening), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a turned screen while it plays moves the target', (
    tester,
  ) async {
    await Finishing.pump(tester, size: const Size(390, 844), settle: false);
    await tester.pump(const Duration(milliseconds: 500));

    tester.view.physicalSize = const Size(430, 932);
    await tester.pumpAndSettle();

    expect(find.byType(FinishOpening), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a drag of the page puts the keyboard away', (tester) async {
    final page = await Finishing.pump(tester, size: const Size(390, 1100));
    await page.tap('Add a note');
    expect(tester.testTextInput.isVisible, isTrue);

    await tester.drag(find.byType(ResultsCard), const Offset(0, 100));
    await tester.pumpAndSettle();

    expect(tester.testTextInput.isVisible, isFalse);
  });

  testWidgets('the button makes way for the keyboard of the note', (
    tester,
  ) async {
    final page = await Finishing.pump(tester, size: const Size(360, 780));
    addTearDown(tester.view.resetViewInsets);
    await tester.scrollUntilVisible(
      find.text('Add a note'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await page.tap('Add a note');
    final field = find.byType(TextField);
    bool focused() => tester
        .state<EditableTextState>(find.byType(EditableText))
        .widget
        .focusNode
        .hasFocus;
    expect(focused(), isTrue);

    tester.view.viewInsets = const FakeViewPadding(bottom: 320);
    await tester.pumpAndSettle();
    expect(find.text('Done'), findsNothing);
    // The field is above the keyboard.
    expect(tester.getRect(field).bottom, lessThanOrEqualTo(780 - 320));
    expect(tester.getRect(field).top, greaterThanOrEqualTo(0));

    // A tap beside the field ends typing.
    await tester.tapAt(Offset(4, tester.getRect(field).center.dy));
    await tester.pump();
    expect(focused(), isFalse);
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    expect(find.text('Done'), findsOneWidget);
    expect(page.stores.session.current, isNotNull);
  });

  testWidgets('without a running workout there is nothing', (tester) async {
    await Finishing.pump(tester, variant: SampleVariant.full);

    expect(find.text('No workout is running'), findsOneWidget);
    expect(find.text('Done'), findsNothing);
  });

  testWidgets('closing in the middle of the opening', (tester) async {
    await Finishing.pump(tester, settle: false);
    await tester.pump(const Duration(milliseconds: 700));

    await tester.pumpWidget(const SizedBox());

    expect(tester.takeException(), isNull);
  });

  testWidgets('targets are large enough and labelled', (tester) async {
    await Finishing.pump(tester);

    await expectAccessibleTargets(tester);
  });

  testWidgets('large text fits on a narrow screen', (tester) async {
    final page = await Finishing.pump(
      tester,
      size: const Size(360, 780),
      textScale: 2,
      settle: false,
    );
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.takeException(), isNull);
    }
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -900));
    await tester.pumpAndSettle();
    await page.tap('Add a note');

    expect(tester.takeException(), isNull);
  });

  testWidgets('with less motion it is there at once', (tester) async {
    final page = await Finishing.pump(tester, calm: true, settle: false);

    expect(find.byType(FinishOpening), findsNothing);
    expect(page.haptics, ['HapticFeedbackType.heavyImpact']);
    await tester.pumpAndSettle();
    await page.back();
    await page.open();
    expect(page.haptics, hasLength(1));
  });

  testWidgets('a new milestone shows on its own screen after saving', (
    tester,
  ) async {
    // Half the body weight and more with the bench press.
    final page = await Finishing.pump(
      tester,
      prepare: heavier({'Bench press': 120}),
    );
    final before = page.stores.history.workouts.length;

    await tester.tap(find.text('Done'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await drawMedals(tester);

    expect(find.byType(NewMedalView), findsOneWidget);
    expect(page.stores.history.workouts, hasLength(before + 1));

    await tester.tap(find.bySemanticsLabel('Continue'));
    await tester.pumpAndSettle();
    expect(find.byType(FinishPage), findsNothing);
  });

  testWidgets('the note about the plan comes after a medal', (tester) async {
    final page = await Finishing.pump(
      tester,
      prepare: (stores) async {
        await heavier({'Bench press': 120})(stores);
        await changedToday()(stores);
      },
    );
    await page.tap('Pull-up, Added today, keep in Push day');

    await tester.tap(find.text('Done'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await drawMedals(tester);
    expect(find.byType(NewMedalView), findsOneWidget);
    expect(find.text('Push day updated'), findsNothing);

    await tester.tap(find.bySemanticsLabel('Continue'));
    await tester.pumpAndSettle();

    expect(find.text('Push day updated'), findsOneWidget);
    expect(pushDay(page.stores).map((e) => e.$1), contains('Pull-up'));
    await page.expireNotes();
  });

  testWidgets('a great jump is announced once, also without motion', (
    tester,
  ) async {
    final said = <String>[];
    tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler(
      SystemChannels.accessibility,
      (message) async {
        final map = message! as Map<Object?, Object?>;
        if (map['type'] == 'announce') {
          said.add('${(map['data']! as Map)['message']}');
        }
      },
    );
    final page = await Finishing.pump(
      tester,
      calm: true,
      prepare: (stores) async =>
          greatJump((stores.session as SampleSessionStore).data, whole: true),
    );
    await page.back();
    await page.open();

    expect(said, ['Front squat, plus 9% in 6 weeks']);
    expect(find.byType(JumpWords), findsNothing);
  });

  testWidgets('Done keeps the chosen changes and leaves the workout', (
    tester,
  ) async {
    final page = await Finishing.pump(tester, prepare: changedToday());
    final before = pushDay(page.stores);
    await page.tap('Pull-up, Added today, keep in Push day');
    await page.tap('${before.last.$1}, Left out today, keep in Push day');

    await page.tap('Done');

    expect(find.byType(FinishPage), findsNothing);
    expect(find.text('Push day updated'), findsOneWidget);
    expect(pushDay(page.stores), [
      ...before.take(before.length - 1),
      ('Pull-up', 3),
    ]);
    final saved = page.stores.history.workouts.first;

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(pushDay(page.stores), before);
    expect(page.stores.history.workouts.first.id, saved.id);
  });

  testWidgets('without a switch on the plan stays and nothing is said', (
    tester,
  ) async {
    final page = await Finishing.pump(tester, prepare: changedToday());
    final before = pushDay(page.stores);

    await page.tap('Done');

    expect(pushDay(page.stores), before);
    expect(find.text('Push day updated'), findsNothing);
  });

  testWidgets('an empty workout offers nothing to keep', (tester) async {
    await Finishing.pump(
      tester,
      variant: SampleVariant.full,
      prepare: cardioOnly,
    );

    expect(find.textContaining('Keep this in'), findsNothing);
  });

  testWidgets('a workout of warm-ups only can be finished', (tester) async {
    final page = await Finishing.pump(
      tester,
      prepare: (stores) async {
        final session = stores.session;
        await session.discard();
        await session.startEmpty();
        await session.addExercise(
          stores.exercises.all.firstWhere((e) => e.name == 'Bench press'),
        );
        final bench = session.current!.exercises.single;
        await session.setKind(bench.id, bench.sets.first.id, SetKind.warmUp);
        await session.logSet(
          bench.id,
          const SetEntry.strength(reps: 10, kg: 20),
        );
      },
    );

    expect(tester.takeException(), isNull);
    expect(find.textContaining('NaN'), findsNothing);
    final before = page.stores.history.workouts.length;
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(page.stores.history.workouts, hasLength(before + 1));
    expect(page.stores.history.workouts.first.setCount, 0);
  });
}
