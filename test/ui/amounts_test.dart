import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/domain/wording.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/ui/amounts.dart';
import 'package:zenith/ui/icons.dart';
import 'package:zenith/ui/press.dart';
import 'package:zenith/ui/training.dart';

import '../helpers/redesign_checks.dart';
import 'training/parent.dart';

/// Opens a sheet and returns what it closes with.
Future<List<Object?>> _open(
  WidgetTester tester,
  Future<Object?> Function(BuildContext) show, {
  double textScale = 1,
}) async {
  final results = <Object?>[];
  await pumpZ(
    tester,
    Builder(
      builder: (context) => GestureDetector(
        onTap: () async => results.add(await show(context)),
        child: const Text('open'),
      ),
    ),
    size: const Size(360, 780),
    textScale: textScale,
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return results;
}

Future<void> _tap(WidgetTester tester, String label) async {
  await tester.tap(find.bySemanticsLabel(label).first);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('an amount is a button only with something to change', (
    tester,
  ) async {
    var taps = 0;
    await pumpZ(
      tester,
      ZAmount('48', 'minutes', color: CoverTones.light.looks.first.ink),
    );
    expect(find.byType(ZGlyph), findsNothing);
    expect(find.byType(ZTap), findsNothing);

    await pumpZ(
      tester,
      ZAmount(
        '1394',
        'minutes',
        color: CoverTones.light.looks.first.ink,
        pencil: true,
        changeLabel: 'Workout time, 1394 minutes, change',
        onChange: () => taps++,
      ),
      textScale: 2,
    );
    await expectAccessibleTargets(tester);
    await tester.tap(
      find.bySemanticsLabel('Workout time, 1394 minutes, change'),
    );

    expect(taps, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('keeps the time only on Save', (tester) async {
    final results = await _open(
      tester,
      (context) => showWorkoutTimeSheet(context, 48),
    );
    await _tap(tester, 'More');
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(results, [null]);

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await _tap(tester, 'Less');
    await _tap(tester, 'Save');
    expect(results, [null, 47]);
  });

  testWidgets('the time goes from 1 to 300', (tester) async {
    final results = await _open(
      tester,
      (context) => showWorkoutTimeSheet(context, 300),
    );
    await _tap(tester, 'More');
    await _tap(tester, 'Save');

    expect(results, [300]);
  });

  testWidgets('holding a step repeats', (tester) async {
    final results = await _open(
      tester,
      (context) => showWorkoutTimeSheet(context, 100),
    );
    final hold = await tester.startGesture(
      tester.getCenter(find.bySemanticsLabel('More')),
    );
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await hold.up();
    await tester.pumpAndSettle();
    await _tap(tester, 'Save');

    expect(results.single! as int, greaterThan(103));
  });

  testWidgets('an untouched weight in lb is not converted back', (
    tester,
  ) async {
    final results = await _open(
      tester,
      (context) => showBodyWeightSheet(context, kg: 78.4, unit: WeightUnit.lb),
    );
    expect(find.text('172.8'), findsOneWidget);
    expect(
      tester.widget<ZRuler>(find.byType(ZRuler)).grid,
      const StepGrid(0.1),
    );
    await _tap(tester, 'Save');

    expect(results, [78.4]);
  });

  testWidgets('steps of 0.1 lb, also onto odd tenths', (tester) async {
    final results = await _open(
      tester,
      (context) => showBodyWeightSheet(context, kg: 78.4, unit: WeightUnit.lb),
    );
    await _tap(tester, 'More');
    await _tap(tester, 'Save');

    expect(
      weightIn(results.single! as double, WeightUnit.lb),
      closeTo(172.9, 0.001),
    );
  });

  testWidgets('the number follows the ruler, Save takes where it stops', (
    tester,
  ) async {
    final results = await _open(
      tester,
      (context) => showWorkoutTimeSheet(context, 50),
    );

    await flickAndCatchRolling(tester);
    final between = int.parse(rollingText(tester));
    await tester.tap(find.bySemanticsLabel('Save'));
    await tester.pumpAndSettle();

    expect(results.single! as int, greaterThan(between));
  });

  testWidgets('fits large text and has targets', (tester) async {
    await _open(
      tester,
      (context) => showBodyWeightSheet(context, kg: 300, unit: WeightUnit.kg),
      textScale: 2,
    );

    expect(tester.takeException(), isNull);
    await expectAccessibleTargets(tester);
  });
}
