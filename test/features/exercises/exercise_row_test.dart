import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/features/exercises/exercise_row.dart';
import 'package:zenith/ui/icons.dart';

import '../../helpers/redesign_checks.dart';
import 'exercises_harness.dart';

void main() {
  const bare = ExerciseInfo(
    id: 'carry',
    name: 'A carry with a very long name that has to wrap onto a second line',
    kind: ExerciseKind.strength,
    equipment: Equipment.barbell,
  );

  test('names the muscle and the equipment', () {
    expect(exerciseLine(bare), 'Barbell');
    final squat = sampleStores().exercises.byId('front-squat')!;
    expect(exerciseLine(squat), 'Quads, barbell');
    final bike = sampleStores().exercises.byId('exercise-bike')!;
    expect(exerciseLine(bike), 'Cardio, machine');
  });

  testWidgets('has one target for the row, the info and the mark', (
    tester,
  ) async {
    final taps = <String>[];
    final row = ExerciseRow(
      exercise: bare,
      added: true,
      onTap: () => taps.add('row'),
      onInfo: () => taps.add('info'),
    );
    await pumpZ(tester, row);

    expect(find.byType(EquipmentIcon), findsOneWidget);
    await tap(tester, 'About ${bare.name}');
    await tap(tester, 'Take out ${bare.name}');
    await tap(tester, '${bare.name}, Barbell');

    expect(taps, ['info', 'row', 'row']);
    await expectAccessibleTargets(tester);
    await expectFitsLargeText(tester, row);
  });

  testWidgets('says why it cannot be chosen', (tester) async {
    var taps = 0;
    await pumpZ(
      tester,
      ExerciseRow(
        exercise: bare,
        detail: 'In this workout',
        onTap: null,
        onInfo: () => taps++,
      ),
    );

    expect(find.text('In this workout'), findsOneWidget);
    final label = '${bare.name}, Barbell, In this workout';
    expect(
      tester.getSemantics(find.bySemanticsLabel(label)),
      matchesSemantics(label: label, isButton: true, hasEnabledState: true),
    );
    await tap(tester, 'About ${bare.name}');
    expect(taps, 1);
  });
}
