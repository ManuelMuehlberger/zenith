import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/app_state.dart';
import 'package:zenith/app/routes.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/features/first_start/first_start_page.dart';
import 'package:zenith/features/strength/strength_page.dart';
import 'package:zenith/features/volume/volume_page.dart';
import 'package:zenith/ui/navigation.dart';

import '../helpers/redesign_checks.dart';

/// Every route with the title of its placeholder page and what it was given.
final _routes = <(String, Future<Object?> Function(BuildContext), String?)>[
  ('Running workout', Routes.runningWorkout, null),
  ('Finish', Routes.finishWorkout, null),
  ('Workout', (c) => Routes.plan(c, 'push'), 'planId: push'),
  (
    'Add exercises',
    (c) => Routes.pickExercises(c, single: true),
    'single: true',
  ),
  ('Exercises', Routes.exerciseLibrary, null),
  ('Exercise', (c) => Routes.exerciseInfo(c, 'bench'), 'id: bench'),
  (
    'Own exercise',
    (c) => Routes.ownExercise(c, name: 'Zercher'),
    'name: Zercher',
  ),
  ('Strength', Routes.strength, null),
  ('Barbell row', (c) => Routes.exerciseProgress(c, 'barbell-row'), null),
  ('Volume', Routes.volume, null),
  ('Body weight', Routes.bodyWeight, null),
  ('History', Routes.history, null),
  ('Workout time', Routes.workoutTime, null),
  ('Past workout', (c) => Routes.pastWorkout(c, 'w1'), 'id: w1'),
  ('Achievements', Routes.achievements, null),
  ('Profile', Routes.profile, null),
];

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

  testWidgets('closing the picker gives no exercises', (tester) async {
    final context = await _pumpStart(tester);
    final chosen = Routes.pickExercises(context);
    await tester.pumpAndSettle();

    await tester.tap(find.bySemanticsLabel('Back'));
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
}
