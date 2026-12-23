import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/ui/training.dart';

import '../helpers/redesign_checks.dart';

String _whole(double value) => value.toStringAsFixed(0);

void main() {
  testWidgets('wheel and ruler move one step and stop at the end', (
    tester,
  ) async {
    final values = <double>[];
    var opened = 0;
    await pumpZ(
      tester,
      Column(
        children: [
          NumberWheel(
            value: 1,
            step: 1,
            min: 1,
            max: 50,
            format: _whole,
            onChanged: values.add,
            onTapValue: () => opened++,
            label: 'Reps',
          ),
          ZRuler(
            value: 70,
            step: 5,
            min: 20,
            max: 300,
            major: 10,
            format: _whole,
            label: 'Body weight',
            onChanged: values.add,
          ),
        ],
      ),
    );

    await tester.tap(find.text('2'));
    await tester.tap(find.text('1'));
    await tester.tap(find.text('+'));
    await tester.tap(find.text('−'));

    expect(values, [2, 75, 65]);
    expect(opened, 1);
    expect(find.text('0'), findsNothing);
  });

  testWidgets('a plate adds one per side', (tester) async {
    final values = <double>[];
    await pumpZ(
      tester,
      BarbellPicker(kg: 60, unit: WeightUnit.kg, onChanged: values.add),
    );

    await tester.tap(find.text('5'));
    await tester.tap(find.text('60 kg'));

    expect(values, [70, 57.5]);
  });

  testWidgets('dial and rail show what they are given', (tester) async {
    var taps = 0;
    await pumpZ(
      tester,
      Column(
        children: [
          const BarbellView(kg: 62.5, unit: WeightUnit.kg),
          TickDial(
            share: 0.5,
            value: '5:00',
            caption: 'of 10 min',
            onTap: () => taps++,
          ),
          const ExerciseRail(mark: RailMark.current, child: Text('rail row')),
        ],
      ),
    );

    await tester.tap(find.text('5:00'));

    expect(taps, 1);
    expect(find.text('62.5 kg'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('rail row')).dx,
      tester.getTopLeft(find.byType(ExerciseRail)).dx + 52,
    );
  });
}
