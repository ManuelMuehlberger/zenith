import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/domain/wording.dart';
import 'package:zenith/ui/training.dart';

import '../../helpers/weight_taps.dart';
import 'plan_harness.dart';

/// Push day with the exercise [name] alone, its three sets of 8 at [kg], and
/// its sheet with the second set open and the weight picker over it.
Future<SampleStores> _picker(
  WidgetTester tester,
  String name, {
  WeightUnit unit = WeightUnit.kg,
  double kg = 20,
}) async {
  final stores = sampleStores();
  if (unit == WeightUnit.lb) await usePounds(stores);
  final plan = pushDayOf(stores);
  var info = stores.exercises.all.firstWhere((e) => e.name == name);
  if (name == 'Leg press') {
    await stores.exercises.setLoadsPlates(info.id, true);
    info = stores.exercises.byId(info.id)!;
  }
  await stores.plans.savePlan(
    WorkoutPlan(
      id: plan.id,
      name: plan.name,
      style: plan.style,
      color: plan.color,
      exercises: [
        PlannedExercise(
          id: 'only',
          exercise: info,
          way: WeightWay.fixed,
          restSeconds: 90,
          sets: List.filled(3, SetEntry.strength(reps: 8, kg: kg)),
        ),
      ],
    ),
  );
  await pumpPlan(tester, stores: stores, fixed: false);
  await tester.tap(find.bySemanticsLabel(RegExp('^$name, ')));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Each set'));
  await tester.pumpAndSettle();
  await tester.tap(find.bySemanticsLabel(RegExp('^Set 2, ')));
  await tester.pumpAndSettle();
  final field = tester.getRect(
    find.byWidgetPredicate((w) => w is NumberField && w.label == 'Weight'),
  );
  await tester.tapAt(field.centerLeft + const Offset(30, 0));
  await tester.pumpAndSettle();
  return stores;
}

void main() {
  for (final tap in weightTaps) {
    testWidgets('one tap on ${tap.exercise} plans ${tap.to} ${tap.unit.name}', (
      tester,
    ) async {
      final stores = await _picker(
        tester,
        tap.exercise,
        unit: tap.unit,
        kg: tap.from / weightIn(1, tap.unit),
      );

      await tap.make(tester);
      await stored(tester);

      final set = pushDayOf(stores).exercises.single.sets[1];
      expect(set.kg, closeTo(tap.to / weightIn(1, tap.unit), 1e-9));
    });
  }

  testWidgets('pounds step by pounds', (tester) async {
    await _picker(tester, 'Bench press', unit: WeightUnit.lb);

    expect(find.bySemanticsLabel('44 lb'), findsOneWidget);
    await tap(tester, 'More weight');
    expect(find.bySemanticsLabel('45 lb'), findsOneWidget);
    expect(
      tester.widget<ZWeightPicker>(find.byType(ZWeightPicker)).unit,
      WeightUnit.lb,
    );
  });

  testWidgets('the sizes of the gym open in place of the picker, which comes '
      'back', (tester) async {
    await _picker(tester, 'Incline dumbbell');
    final picker = find.byType(ZWeightPicker);
    expect(tester.widget<ZWeightPicker>(picker).equipment, Equipment.dumbbell);

    tester.widget<ZWeightPicker>(picker).onDumbbells!();
    await tester.pumpAndSettle();
    expect(find.text('Dumbbells in your gym'), findsOneWidget);
    await tap(tester, 'Done');

    expect(picker, findsOneWidget);
    expect(find.text('Set 2'), findsOneWidget);
  });

  testWidgets('a machine can be said to take plates', (tester) async {
    await _picker(tester, 'Leg press');
    final picker = find.byType(ZWeightPicker);
    final before = tester.widget<ZWeightPicker>(picker).loadsPlates;

    await tap(tester, 'This machine takes plates');

    expect(tester.widget<ZWeightPicker>(picker).loadsPlates, !before);
  });
}
