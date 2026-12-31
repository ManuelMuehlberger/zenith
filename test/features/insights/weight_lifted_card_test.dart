import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/domain/session.dart';
import 'package:zenith/domain/wording.dart';
import 'package:zenith/features/insights/weight_lifted_card.dart';

import '../../helpers/dark.dart';
import 'insights_harness.dart';

void _nothing() {}

RawImage _picture(WidgetTester tester) => tester.widget(find.byType(RawImage));

double _height(WidgetTester tester) =>
    tester.getSize(find.byType(WeightLiftedCard)).height;

const _assisted = ExerciseInfo(
  id: 'assisted-pull-up',
  name: 'Assisted pull-up',
  kind: ExerciseKind.strength,
  equipment: Equipment.machine,
);

void main() {
  testWidgets('shows the unit and says the whole number', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpCard(
      tester,
      const WeightLiftedCard(
        parts: [9000, 9340],
        unit: WeightUnit.kg,
        onTap: _nothing,
      ),
    );
    expect(find.text('Weight lifted'), findsOneWidget);
    expect(find.text('kg'), findsOneWidget);
    expect(find.bySemanticsLabel('Weight lifted, 18,340 kg'), findsOneWidget);
    expect(_height(tester), 180);
    semantics.dispose();
  });

  testWidgets('converts to lb', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpCard(
      tester,
      const WeightLiftedCard(
        parts: [1000],
        unit: WeightUnit.lb,
        onTap: _nothing,
      ),
    );
    expect(find.bySemanticsLabel('Weight lifted, 2,205 lb'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('draws once and again only after a change', (tester) async {
    Future<void> show(List<double> parts) => pumpCard(
      tester,
      WeightLiftedCard(parts: parts, unit: WeightUnit.kg, onTap: _nothing),
    );
    await show([100, 200]);
    final first = _picture(tester).image;
    await show([100, 200]);
    expect(_picture(tester).image, same(first));
    await show([100, 300]);
    expect(_picture(tester).image, isNot(same(first)));
  });

  testWidgets('large text makes room above the picture', (tester) async {
    await pumpCard(
      tester,
      const WeightLiftedCard(
        parts: [1234567],
        unit: WeightUnit.lb,
        onTap: _nothing,
      ),
      textScale: 2,
      width: 320,
    );
    expect(tester.takeException(), isNull);
    expect(_height(tester), closeTo(201.25, 0.01));
  });

  for (final frame in [Timeframe.days7, Timeframe.weeks4, Timeframe.months6]) {
    testWidgets('${frame.label} add up the history', (tester) async {
      final semantics = tester.ensureSemantics();
      final stores = sampleStores();
      final data = read(frame, stores);
      final kg = data.workouts.fold<double>(0, (sum, w) => sum + w.totalKg);
      await pumpInsights(tester, stores: stores, frame: frame);
      expect(
        find.bySemanticsLabel('Weight lifted, ${numberText(kg.round())} kg'),
        findsOneWidget,
      );
      semantics.dispose();
    });
  }

  testWidgets('"All" and a new profile have no such card', (tester) async {
    await pumpInsights(tester, frame: Timeframe.all);
    expect(find.byType(WeightLiftedCard), findsNothing);
    await pumpInsights(tester, stores: sampleStores(SampleVariant.empty));
    expect(find.byType(WeightLiftedCard), findsNothing);
  });

  testWidgets('no card for a workout of assisted pull-ups only', (
    tester,
  ) async {
    final stores = sampleStores(SampleVariant.empty);
    await stores.session.startEmpty();
    await stores.session.addExercise(_assisted);
    await stores.session.logSet(
      stores.session.current!.exercises.single.id,
      const SetEntry.strength(reps: 10, kg: 20),
    );
    await stores.session.finish(const FinishDetails(minutes: 30));
    final data = read(Timeframe.days7, stores);

    expect(data.workouts.single.totalKg, 0);
    expect(WeightLiftedCard.of(data, _nothing), isNull);
    await pumpInsights(tester, stores: stores);
    expect(find.byType(WeightLiftedCard), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('no card when nothing was lifted', (tester) async {
    final stores = await oneWorkout(ExerciseKind.cardio);
    expect(
      WeightLiftedCard.of(read(Timeframe.days7, stores), _nothing),
      isNull,
    );
  });

  testWidgets('draws again when the appearance changes', (tester) async {
    Future<void> show(Brightness brightness) => pumpCard(
      tester,
      inDark(
        const WeightLiftedCard(
          parts: [100, 200],
          unit: WeightUnit.kg,
          onTap: _nothing,
        ),
        dark: brightness == Brightness.dark,
      ),
    );
    await show(Brightness.light);
    final light = _picture(tester).image;
    await show(Brightness.dark);
    expect(_picture(tester).image, isNot(same(light)));
  });
}
