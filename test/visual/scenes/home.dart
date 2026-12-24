import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/app_scope.dart';
import 'package:zenith/dev/sample_session_store.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/history.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/features/home/home_page.dart';

import '../scene.dart';

/// The pictures show the male figure, the sample profile has the female one.
Future<void> _male(WidgetTester tester) async {
  final stores = AppScope.of(tester.element(find.byType(HomePage)));
  final profile = stores.profile.profile!;
  await stores.profile.save(profile.copyWith(figure: FigureShape.male));
  await tester.pumpAndSettle();
}

/// Adds a Push day done today with [weights] per exercise, as planned else.
Future<void> _trained(
  WidgetTester tester, {
  required List<double> weights,
  required int minutes,
}) async {
  final stores = AppScope.of(tester.element(find.byType(HomePage)));
  final data = (stores.session as SampleSessionStore).data;
  final plan = data.plans.firstWhere((plan) => plan.id == 'push-day');
  data
    ..history.insert(
      0,
      PastWorkout(
        id: 'today',
        planId: plan.id,
        name: plan.name,
        style: plan.style,
        color: plan.color,
        startedAt: DateTime(2026, 12, 22, 17),
        minutes: minutes,
        exercises: [
          for (final (index, planned) in plan.exercises.indexed)
            PastExercise(
              id: planned.id,
              exercise: planned.exercise,
              sets: [
                for (final set in planned.sets)
                  SetEntry.strength(reps: set.reps, kg: weights[index]),
              ],
            ),
        ],
      ),
    )
    ..changed();
  await tester.pumpAndSettle();
}

Future<void> _calendar(WidgetTester tester) async {
  await _male(tester);
  final open = find.bySemanticsLabel(RegExp('Open the calendar'));
  await tester.ensureVisible(open);
  await tester.pumpAndSettle();
  await tester.tap(open);
  await tester.pumpAndSettle();
  // The pictures show the page from its top.
  tester
      .state<ScrollableState>(find.byType(Scrollable).first)
      .position
      .jumpTo(0);
}

Future<void> _afterWorkout(WidgetTester tester) async {
  await _male(tester);
  await _trained(tester, weights: [62.5, 40, 22, 10], minutes: 48);
}

Future<void> _afterFirst(WidgetTester tester) async {
  await _male(tester);
  await _trained(tester, weights: [40, 25, 12, 5], minutes: 52);
}

const homeScenes = <Scene>[
  Scene('home', act: _male),
  Scene('home-calendar', act: _calendar),
  Scene('home-after-workout', act: _afterWorkout),
  Scene('home-after-first', variant: SampleVariant.firstDay, act: _afterFirst),
  Scene('home-first-day', variant: SampleVariant.firstDay),
  Scene('home-no-plan', variant: SampleVariant.empty),
  Scene('running-home', variant: SampleVariant.running, act: _male),
];
