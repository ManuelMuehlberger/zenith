import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/domain/stores.dart';
import 'package:zenith/features/exercises/exercise_hero.dart';
import 'package:zenith/features/exercises/exercise_info_page.dart';
import 'package:zenith/features/running/break_face.dart';
import 'package:zenith/features/running/card_face.dart';
import 'package:zenith/features/running/keep_awake.dart';
import 'package:zenith/features/running/running_controller.dart';
import 'package:zenith/features/running/page_tint.dart';
import 'package:zenith/features/running/running_workout_page.dart';
import 'package:zenith/features/running/set_fields.dart';
import 'package:zenith/features/running/value_panel.dart';
import 'package:zenith/features/running/workout_window.dart';
import 'package:zenith/ui/icons.dart';
import 'package:zenith/ui/training.dart';

import '../../helpers/redesign_checks.dart';
import 'running_harness.dart';

const _longName = 'Single arm cable lateral raise with a very long name indeed';

/// A new workout with the first exercise of [plan], or with [cardio], in
/// place of the running one.
Future<void> Function(SampleStores) _fresh({int? sets, bool cardio = false}) =>
    (stores) async {
      await stores.session.discard();
      final plan = stores.plans.plans.first;
      if (cardio) {
        final rowing = catalogue(stores, 'Rowing machine');
        return stores.session.start(cardioPlan(rowing));
      }
      final first = plan.exercises.first;
      await stores.session.start(
        WorkoutPlan(
          id: plan.id,
          name: plan.name,
          style: plan.style,
          color: plan.color,
          exercises: [
            PlannedExercise(
              id: first.id,
              exercise: first.exercise,
              restSeconds: first.restSeconds,
              sets: [
                for (var i = 0; i < (sets ?? first.sets.length); i++)
                  first.sets.first,
              ],
            ),
            ...plan.exercises.skip(1),
          ],
        ),
      );
    };

/// All of [finder] shows in the content of the card, above the button.
void _expectWhole(WidgetTester tester, Finder finder) {
  final view = tester.getRect(
    find.descendant(
      of: find.byType(FaceView),
      matching: find.byType(SingleChildScrollView),
    ),
  );
  final part = tester.getRect(finder);
  expect(part.top, greaterThanOrEqualTo(view.top - 0.5));
  expect(part.bottom, lessThanOrEqualTo(view.bottom + 0.5));
}

void main() {
  testWidgets('the colour of the cover lies behind the top of the page', (
    tester,
  ) async {
    final page = await Running.pump(tester);

    final tint = tester.widget<PageTint>(find.byType(PageTint));
    expect(tint.color, page.workout.color);
    final ground = find.descendant(
      of: find.byType(PageTint),
      matching: find.byType(DecoratedBox),
    );
    // From the very top, over the whole width.
    expect(tester.getRect(ground), const Rect.fromLTWH(0, 0, 390, 330));
  });

  for (final (size, padding) in const [
    (Size(390, 844), FakeViewPadding(top: 47, bottom: 34)),
    (Size(360, 740), FakeViewPadding(top: 24, bottom: 48)),
  ]) {
    for (final scale in [1.0, 1.95, 2.0]) {
      for (final (name, sets, cardio) in const [
        ('with a best and last time', null, false),
        ('with one set', 1, false),
        ('with five sets', 5, false),
        ('for cardio', null, true),
      ]) {
        testWidgets('at $scale on ${size.width} the open set is whole $name', (
          tester,
        ) async {
          tester.view.padding = padding;
          await Running.pump(
            tester,
            size: size,
            textScale: scale,
            prepare: _fresh(sets: sets, cardio: cardio),
          );

          if (cardio) {
            _expectWhole(tester, find.bySemanticsLabel('Time, type it in'));
            _expectWhole(
              tester,
              find.textContaining('Goal ', findRichText: true),
            );
          } else {
            _expectWhole(tester, find.byKey(const ValueKey('active')));
          }
          // At normal size the large cover is as large as ever.
          if (scale == 1 && !cardio) {
            final window = tester.widget<WorkoutWindow>(
              find.byType(WorkoutWindow),
            );
            expect(window.titles.cover, 148);
          }
        });
      }

      testWidgets('at $scale on ${size.width} a later open set is whole', (
        tester,
      ) async {
        tester.view.padding = padding;
        await Running.pump(tester, size: size, textScale: scale);

        _expectWhole(tester, find.byKey(const ValueKey('active')));
      });
    }
  }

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

  testWidgets('a tap on the name opens the exercise above the workout', (
    tester,
  ) async {
    final page = await Running.pump(tester);
    final before = page.workout.currentExerciseId;

    await tester.tap(find.bySemanticsLabel(RegExp('open exercise')).first);
    await tester.pumpAndSettle();
    expect(find.byType(ExerciseInfoPage), findsOneWidget);
    expect(find.byType(ExerciseHero), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Back').first);
    await tester.pumpAndSettle();

    expect(page.workout.currentExerciseId, before);
    expect(find.text('Log set 2'), findsOneWidget);
  });

  testWidgets('the name of an exercise never done opens the steps', (
    tester,
  ) async {
    await Running.pump(
      tester,
      variant: SampleVariant.full,
      prepare: (stores) =>
          stores.session.start(cardioPlan(catalogue(stores, 'Rowing machine'))),
    );

    await tester.tap(find.bySemanticsLabel(RegExp('open exercise')).first);
    await tester.pumpAndSettle();

    expect(find.byType(ExerciseInfoPage), findsOneWidget);
    expect(find.byType(ExerciseHero), findsNothing);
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

  testWidgets('the live card opens the list of exercises, once', (
    tester,
  ) async {
    final running = await Running.pump(tester);

    running.stores.liveTarget!.value = LiveTarget.addExercise;
    await tester.pumpAndSettle();

    expect(running.stores.liveTarget!.value, isNull);
    expect(find.text('Add exercises'), findsOneWidget);
    // A second tap on the card while it is open adds no second picker.
    running.stores.liveTarget!.value = LiveTarget.addExercise;
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Add exercises'), findsNothing);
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
      greaterThanOrEqualTo(tester.getBottomLeft(find.byType(SetFields)).dy),
    );
  });

  /// Taps [first], and 116 ms later [second], like a finger that taps twice.
  Future<void> twice(WidgetTester tester, String first, String second) async {
    await tester.tap(find.text(first));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 116));
    await tester.tap(find.text(second), warnIfMissed: false);
    await tester.pumpAndSettle();
  }

  testWidgets('a double tap on "Log set" logs one set without a break', (
    tester,
  ) async {
    final page = await Running.pump(
      tester,
      prepare: (stores) =>
          stores.profile.save(const Profile(name: 'Alex', restTimer: false)),
    );

    await twice(tester, 'Log set 2', 'Log set 3');
    expect(page.logged('Overhead press'), hasLength(2));

    // A deliberate tap a moment later works.
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Log set 3'));
    await tester.pumpAndSettle();
    expect(page.logged('Overhead press'), hasLength(3));
  });

  for (final button in ['Skip', '+30 s']) {
    testWidgets('the second tap of "Log set" does not hit "$button"', (
      tester,
    ) async {
      final page = await Running.pump(tester);

      await tester.tap(find.text('Log set 2'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 116));
      final end = page.stores.session.rest!.endsAt;
      await tester.tap(find.text(button), warnIfMissed: false);
      await tester.pump();

      expect(page.stores.session.rest?.endsAt, end);
      await tester.pumpAndSettle();
    });
  }

  testWidgets('what was entered is still there after minimising', (
    tester,
  ) async {
    final page = await Running.pump(tester);
    await page.tap('Weight');
    await page.tap('More weight');
    await page.tap('Done');

    await tester.pumpWidget(const SizedBox());
    await pumpZ(tester, const RunningWorkoutPage(), stores: page.stores);
    await tester.pumpAndSettle();
    await page.tap('Log set 2');

    expect(page.logged('Overhead press').last.kg, 42.5);
  });

  testWidgets('notes the set that was just logged', (tester) async {
    final page = await Running.pump(tester);

    await page.tap('Log set 2');

    final set = page.named('Overhead press').sets[1];
    expect(set.logged, isNotNull);
    expect(
      RunningController(stores: page.stores, onError: (_) {}).lastLogged!.setId,
      set.id,
    );
  });

  testWidgets('removing the very last open set says all is done', (
    tester,
  ) async {
    final running = await Running.pump(
      tester,
      variant: SampleVariant.full,
      prepare: (stores) async {
        await stores.session.startEmpty();
        await stores.session.addExercise(catalogue(stores, 'Bench press'));
        final added = stores.session.current!.exercises.single;
        await stores.session.logSet(added.id, added.sets.first.planned);
        stores.session.skipRest();
        while (stores.session.current!.exercises.single.sets.length > 2) {
          await stores.session.removeSet(added.id);
        }
      },
    );

    await running.tap('Exercise options');
    await running.tap('Remove a set');

    expect(find.text('All sets done'), findsWidgets);
    await running.expireNotes();
  });

  testWidgets('the arrow of the way back follows a moved exercise', (
    tester,
  ) async {
    final running = await Running.pump(tester);
    await running.tap('Incline dumbbell');
    final incline = running.named('Incline dumbbell').id;
    expect(find.bySemanticsLabel('Push day'), findsNothing);

    // Behind the next one in the list.
    await running.stores.session.moveExercise(incline, 0);
    await tester.pumpAndSettle();

    final arrow = find.byWidgetPredicate(
      (w) => w is ZGlyph && w.icon == ZIcon.arrowDown,
    );
    expect(arrow, findsOneWidget);
  });

  testWidgets('the machine of the shown exercise is built ahead', (
    tester,
  ) async {
    final page = await Running.pump(
      tester,
      prepare: (stores) =>
          stores.session.addExercise(catalogue(stores, 'Leg press')),
    );
    String? ahead() =>
        tester.widget<MachineAhead>(find.byType(MachineAhead)).exercise?.name;
    expect(ahead(), 'Overhead press');

    await page.tap('Leg press');
    expect(ahead(), 'Leg press');
  });

  group('after a break', () {
    /// A new Push day four months after the last workout.
    Future<void> newDay(SampleStores stores) async {
      await stores.session.discard();
      await stores.session.start(stores.plans.plans.first);
    }

    Future<Running> open(
      WidgetTester tester, {
      Size size = const Size(390, 1000),
      double textScale = 1,
    }) => Running.pump(
      tester,
      size: size,
      textScale: textScale,
      later: const Duration(days: 120),
      prepare: newDay,
    );

    double first(Running page) =>
        page.workout.exercises.first.sets.first.planned.kg;

    testWidgets('offers to start lighter until a set is logged', (
      tester,
    ) async {
      final page = await open(tester);
      expect(find.text('Start lighter?'), findsOneWidget);
      expect(find.textContaining('You last worked out'), findsOneWidget);
      final chosen = first(page);

      await page.tap('As before');
      expect(first(page), greaterThan(chosen));
      await page.tap('20% less');
      expect(first(page), lessThan(chosen));

      await page.tap('Log set 1');
      expect(find.text('Start lighter?'), findsNothing);
    });

    for (final (size, scale) in const [
      (Size(390, 844), 1.0),
      (Size(360, 740), 2.0),
    ]) {
      testWidgets('fits at $scale on ${size.width}', (tester) async {
        await open(tester, size: size, textScale: scale);

        expect(tester.takeException(), isNull);
        expect(find.text('Start lighter?'), findsOneWidget);
        await expectAccessibleTargets(tester);
      });
    }
  });
}
