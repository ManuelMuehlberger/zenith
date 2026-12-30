import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/dumbbells.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/ui/training.dart';

import '../../helpers/redesign_checks.dart';

Future<void> _tap(WidgetTester tester, String label) async {
  await tester.tap(find.bySemanticsLabel(label));
  await tester.pump();
}

void main() {
  testWidgets('picks a colour of the plates', (tester) async {
    PlateColours? picked;
    await pumpZ(
      tester,
      PlateColourChoice(
        selected: PlateColours.zenith,
        onChanged: (colours) => picked = colours,
      ),
    );

    await _tap(tester, 'Iron');

    expect(picked, PlateColours.iron);
    await expectAccessibleTargets(tester);
  });

  testWidgets('steps the heaviest dumbbell within its limits', (tester) async {
    Dumbbells? next;
    Widget stepper(double heaviest) => HeaviestDumbbellStepper(
      dumbbells: Dumbbells(low: 1, high: 2, heaviest: heaviest),
      unit: WeightUnit.kg,
      onChanged: (changed) => next = changed,
    );
    await pumpZ(tester, stepper(80));

    expect(find.text('80 kg'), findsOneWidget);
    await _tap(tester, 'Higher heaviest dumbbell');
    expect(next, isNull);
    await _tap(tester, 'Lower heaviest dumbbell');
    expect(next!.heaviest, 70);
  });

  testWidgets('steps the rest by 15 seconds from 0 to 10 minutes', (
    tester,
  ) async {
    int? next;
    await pumpZ(
      tester,
      RestStepper(seconds: 0, onChanged: (seconds) => next = seconds),
    );

    await _tap(tester, 'Less rest');
    expect(next, isNull);
    await _tap(tester, 'More rest');
    expect(next, 15);
  });

  testWidgets('steps the highest level from 5 to 40', (tester) async {
    int? next;
    await pumpZ(
      tester,
      HighestLevelStepper(level: 40, onChanged: (level) => next = level),
    );

    await _tap(tester, 'Raise the highest level');
    expect(next, isNull);
    await _tap(tester, 'Lower the highest level');
    expect(next, 39);
  });
}
