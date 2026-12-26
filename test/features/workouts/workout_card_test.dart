import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/features/workouts/workout_card.dart';
import 'package:zenith/features/workouts/workouts_selection.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/ui/controls.dart';

import '../../helpers/android_text_scaler.dart';
import '../../helpers/dark.dart';
import '../../helpers/redesign_checks.dart';
import 'workouts_harness.dart';

WorkoutPlan _pushDay() => sampleStores().plans.plans.first;

Widget _card(
  WorkoutPlan plan, {
  WorkoutsSelection? selection,
  List<String>? actions,
}) => SingleChildScrollView(
  child: WorkoutCard(
    plan: plan,
    cards: (
      selection: selection ?? (WorkoutsSelection()..first = plan.id),
      unit: WeightUnit.kg,
      next: (planId, planned) => planned.sets,
      today: DateTime(2026, 12, 22),
      onStart: (plan) => actions?.add('start ${plan.id}'),
      onEdit: (plan) => actions?.add('edit ${plan.id}'),
      carry: null,
    ),
  ),
);

void main() {
  testWidgets('open it lists the exercises with both buttons', (tester) async {
    final actions = <String>[];
    await pumpZ(tester, _card(_pushDay(), actions: actions));

    expect(find.text('Wed 16 Dec'), findsOneWidget);
    expect(find.text('4 × 8'), findsOneWidget);
    expect(find.text('62.5 kg'), findsOneWidget);
    await tester.tap(control('Start workout'));
    await tester.tap(control('Edit'));
    expect(actions, ['start push-day', 'edit push-day']);
  });

  testWidgets('a tap closes and opens it, fading the exercises in', (
    tester,
  ) async {
    await pumpZ(tester, _card(_pushDay()));

    await tap(tester, 'Push day, Wed 16 Dec');
    expect(find.text('Bench press'), findsNothing);

    await tester.tap(control('Push day, Wed 16 Dec'));
    await tester.pump();
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpAndSettle();
    expect(find.text('Bench press'), findsOneWidget);
  });

  testWidgets('every cover colour and a workout never done', (tester) async {
    for (final color in CoverColor.values) {
      final plan = WorkoutPlan(
        id: color.name,
        name: 'New',
        style: CoverStyle.rings,
        color: color,
      );
      await pumpZ(tester, _card(plan));
      expect(control('New'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('on dark only the orange card keeps its black button', (
    tester,
  ) async {
    for (final color in CoverColor.values) {
      final plan = _pushDay();
      await pumpZ(
        tester,
        inDark(
          _card(
            WorkoutPlan(
              id: plan.id,
              name: plan.name,
              style: plan.style,
              color: color,
              exercises: plan.exercises,
            ),
          ),
        ),
      );
      for (final button in tester.widgetList<ZButton>(find.byType(ZButton))) {
        expect(button.onOrange, color == CoverColor.orange);
      }
      final look = ZArt.dark.covers.looks[color.index];
      final name = DefaultTextStyle.of(tester.element(find.text('Push day')));
      expect(name.style.color, look.ink);
    }
  });

  testWidgets('with large text the values go below the names', (tester) async {
    await pumpZ(
      tester,
      _card(_pushDay()),
      size: const Size(360, 780),
      textScale: 2,
    );

    expect(tester.takeException(), isNull);
    expect(
      tester.getTopLeft(find.text('62.5 kg')).dy,
      greaterThan(tester.getTopLeft(find.text('Bench press')).dy),
    );
    expect(
      tester.getTopLeft(control('Edit')).dy,
      greaterThan(tester.getTopLeft(control('Start workout')).dy),
    );
  });

  testWidgets('they do so too where Android enlarges large text less', (
    tester,
  ) async {
    Future<double> below(double setting) async {
      await pumpZ(
        tester,
        MediaQuery(
          data: MediaQueryData(textScaler: AndroidTextScaler(setting)),
          child: _card(_pushDay()),
        ),
      );
      return tester.getTopLeft(find.text('4 × 8')).dy -
          tester.getTopLeft(find.text('Bench press')).dy;
    }

    expect(await below(1), lessThan(10));
    expect(await below(1.3), greaterThan(15));
  });

  testWidgets('a long list of reps goes below the name', (tester) async {
    final first = _pushDay().exercises.first;
    final plan = WorkoutPlan(
      id: 'ten',
      name: 'Ten sets',
      style: CoverStyle.rings,
      color: CoverColor.peach,
      exercises: [
        PlannedExercise(
          id: first.id,
          exercise: first.exercise,
          restSeconds: 60,
          sets: [
            for (var reps = 10; reps < 20; reps++)
              SetEntry.strength(reps: reps, kg: 40),
          ],
        ),
      ],
    );
    await pumpZ(tester, _card(plan), size: const Size(320, 700));

    expect(tester.takeException(), isNull);
    expect(
      tester.getTopLeft(find.text('40 kg')).dy,
      greaterThan(tester.getTopLeft(find.text('Bench press')).dy),
    );
  });

  testWidgets('targets are large enough and labelled', (tester) async {
    await pumpZ(tester, _card(_pushDay()));
    await expectAccessibleTargets(tester);
  });
}
