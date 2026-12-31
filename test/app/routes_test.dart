import 'package:zenith/ui/awards.dart';
import 'package:zenith/features/progress/workout_progress_page.dart';
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/app_state.dart';
import 'package:zenith/app/card_route.dart';
import 'package:zenith/app/routes.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/features/exercises/exercise_info_page.dart';
import 'package:zenith/features/exercises/exercise_library_page.dart';
import 'package:zenith/features/exercises/exercise_picker_page.dart';
import 'package:zenith/features/exercises/exercise_row.dart';
import 'package:zenith/features/finish/finish_page.dart';
import 'package:zenith/features/first_start/first_start_page.dart';
import 'package:zenith/features/history/past_workout_page.dart';
import 'package:zenith/features/own_exercise/own_exercise_page.dart';
import 'package:zenith/features/plan/plan_page.dart';
import 'package:zenith/features/strength/strength_page.dart';
import 'package:zenith/features/volume/volume_page.dart';
import 'package:zenith/ui/controls.dart';
import 'package:zenith/ui/navigation.dart';

import '../helpers/redesign_checks.dart';

/// Every route with a text of its page and what it was given.
final _routes = <(String, Future<Object?> Function(BuildContext), String?)>[
  ('No workout is running', Routes.runningWorkout, null),
  ('Strength', Routes.strength, null),
  ('Mood', Routes.mood, null),
  ('Barbell row', (c) => Routes.exerciseInfo(c, 'barbell-row'), null),
  ('Volume', Routes.volume, null),
  ('Body weight', Routes.bodyWeight, null),
  ('History', Routes.history, null),
  ('Workout time', Routes.workoutTime, null),
  ('Achievements', Routes.achievements, null),
  ('New bests', _allNewBests, null),
  ('Profile', Routes.profile, null),
  ('Gym equipment', Routes.plates, null),
  ('Automatic backup', Routes.autoBackup, null),
];

Future<void> _allNewBests(BuildContext context) =>
    Routes.allAchievements(context, AwardKind.record);

const _start = Key('start');

Future<BuildContext> _pumpStart(WidgetTester tester) async {
  await pumpZ(tester, const SizedBox(key: _start), stores: SampleStores());
  return tester.element(find.byKey(_start));
}

void main() {
  for (final (title, open, given) in _routes) {
    testWidgets('opens $title', (tester) async {
      final context = await _pumpStart(tester);

      unawaited(open(context));
      await tester.pumpAndSettle();

      expect(find.text(title), findsOneWidget);
      if (given != null) expect(find.text(given), findsOneWidget);
    });
  }

  testWidgets('opens the running workout from where a pull left it', (
    tester,
  ) async {
    final context = await _pumpStart(tester);
    final key = GlobalKey();

    unawaited(Routes.runningWorkout(context, pageKey: key, from: 0.5));
    await tester.pump();

    final route = ModalRoute.of(key.currentContext!)!;
    expect(route.animation!.value, greaterThanOrEqualTo(0.5));
    await tester.pumpAndSettle();
  });

  testWidgets('opens Volume filtered to a muscle', (tester) async {
    final context = await _pumpStart(tester);

    unawaited(Routes.volume(context, muscle: Muscle.core));
    await tester.pumpAndSettle();

    expect(
      tester.widget<VolumePage>(find.byType(VolumePage)).muscle,
      Muscle.core,
    );
  });

  testWidgets('opens Strength filtered to a muscle', (tester) async {
    final context = await _pumpStart(tester);

    unawaited(Routes.strength(context, muscle: Muscle.back));
    await tester.pumpAndSettle();

    expect(
      tester.widget<StrengthPage>(find.byType(StrengthPage)).muscle,
      Muscle.back,
    );
  });

  testWidgets('opens the page of a workout', (tester) async {
    final context = await _pumpStart(tester);

    unawaited(Routes.plan(context, 'push-day'));
    await tester.pumpAndSettle();

    expect(tester.widget<PlanPage>(find.byType(PlanPage)).planId, 'push-day');
  });

  testWidgets('opens a new workout inside a folder', (tester) async {
    final context = await _pumpStart(tester);

    unawaited(Routes.plan(context, null, folderId: 'travel'));
    await tester.pumpAndSettle();

    expect(tester.widget<PlanPage>(find.byType(PlanPage)).folderId, 'travel');
  });

  for (final toTabs in [false, true]) {
    testWidgets('the running workout ${toTabs ? 'closes' : 'keeps'} the pages '
        'below it', (tester) async {
      final context = await _pumpStart(tester);
      unawaited(Routes.history(context));
      await tester.pumpAndSettle();
      final history = tester.element(find.text('History'));

      unawaited(Routes.runningWorkout(history, toTabs: toTabs));
      await tester.pumpAndSettle();
      Navigator.of(context).pop();
      await tester.pumpAndSettle();

      expect(find.text('History'), toTabs ? findsNothing : findsOneWidget);
    });
  }

  testWidgets('opens a past workout', (tester) async {
    final context = await _pumpStart(tester);

    unawaited(Routes.pastWorkout(context, 'w1'));
    await tester.pumpAndSettle();

    final page = find.byType(PastWorkoutPage);
    expect(tester.widget<PastWorkoutPage>(page).id, 'w1');
  });

  testWidgets('opens the finish page', (tester) async {
    final context = await _pumpStart(tester);

    unawaited(Routes.finishWorkout(context));
    await tester.pumpAndSettle();

    expect(find.byType(FinishPage), findsOneWidget);
  });

  testWidgets('opens the pages of the exercises', (tester) async {
    final context = await _pumpStart(tester);

    unawaited(Routes.pickExercises(context, single: true));
    await tester.pumpAndSettle();
    final picker = find.byType(ExercisePickerPage);
    expect(tester.widget<ExercisePickerPage>(picker).single, isTrue);
    Navigator.of(context).pop();

    unawaited(Routes.exerciseLibrary(context));
    await tester.pumpAndSettle();
    expect(find.byType(ExerciseLibraryPage), findsOneWidget);
    Navigator.of(context).pop();

    unawaited(Routes.exerciseInfo(context, 'bench-press'));
    await tester.pumpAndSettle();
    final info = find.byType(ExerciseInfoPage);
    expect(tester.widget<ExerciseInfoPage>(info).id, 'bench-press');
  });

  testWidgets('opens the form of an own exercise', (tester) async {
    final context = await _pumpStart(tester);

    unawaited(Routes.ownExercise(context, name: 'Zercher'));
    await tester.pumpAndSettle();

    final form = find.byType(OwnExercisePage);
    expect(tester.widget<OwnExercisePage>(form).name, 'Zercher');
  });

  testWidgets('choosing a replacement gives one, closing none', (tester) async {
    final context = await _pumpStart(tester);
    var chosen = Routes.pickReplacement(
      context,
      replacing: 'bench-press',
      unavailable: {'bench-press'},
    );
    await tester.pumpAndSettle();
    expect(find.text('Also for the chest'), findsOneWidget);
    await tester.tap(find.byType(ZIconButton).first);
    await tester.pumpAndSettle();
    expect(await chosen, isNull);

    chosen = Routes.pickReplacement(
      context,
      replacing: 'bench-press',
      unavailable: {'bench-press'},
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ExerciseRow).first);
    await tester.pumpAndSettle();
    expect(await chosen, isNotNull);
  });

  testWidgets('closing the picker gives no exercises', (tester) async {
    final context = await _pumpStart(tester);
    final chosen = Routes.pickExercises(context);
    await tester.pumpAndSettle();

    await tester.tap(find.byType(ZIconButton));
    await tester.pumpAndSettle();

    expect(await chosen, isEmpty);
  });

  testWidgets('home closes every page and selects its tab', (tester) async {
    final context = await _pumpStart(tester);
    final state = AppState.of(context)..tab.value = ZTab.insights;
    unawaited(Routes.history(context));
    await tester.pumpAndSettle();

    Routes.home(tester.element(find.text('History')));
    await tester.pumpAndSettle();

    expect(state.tab.value, ZTab.home);
    expect(find.text('History'), findsNothing);
    expect(find.byType(FirstStartPage), findsNothing);
  });

  testWidgets('opens every time of a workout, on the one asked for', (
    tester,
  ) async {
    final context = await _pumpStart(tester);

    unawaited(Routes.workoutProgress(context, 'push-day', workoutId: 'w1'));
    await tester.pumpAndSettle();

    final page = tester.widget<WorkoutProgressPage>(
      find.byType(WorkoutProgressPage),
    );
    expect((page.planId, page.workoutId), ('push-day', 'w1'));
  });

  for (final (title, open) in [
    ('Strength', Routes.strengthCard),
    ('Mood', Routes.moodCard),
  ]) {
    testWidgets('opens $title out of its card', (tester) async {
      final context = await _pumpStart(tester);

      unawaited(open(context));
      await tester.pumpAndSettle();

      expect(CardRoute.holds(tester.element(find.text(title))), isTrue);
    });

    testWidgets('opens $title at once with reduced motion', (tester) async {
      await pumpZ(
        tester,
        const SizedBox(key: _start),
        stores: SampleStores(),
        calm: true,
      );

      unawaited(open(tester.element(find.byKey(_start))));
      await tester.pumpAndSettle();

      expect(CardRoute.holds(tester.element(find.text(title))), isFalse);
    });
  }
}
