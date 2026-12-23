import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/features/first_start/weight_step.dart';
import 'package:zenith/ui/training.dart';

import '../../helpers/redesign_checks.dart';
import '../../ui/training/parent.dart';
import 'first_start_harness.dart';

/// The step with a state of its own.
Widget _step({
  double kg = 78.4,
  WeightUnit unit = WeightUnit.kg,
  void Function(double)? onKg,
}) => StatefulBuilder(
  builder: (context, setState) => scrolling(
    WeightStep(
      kg: kg,
      unit: unit,
      onKg: (value) {
        onKg?.call(value);
        setState(() => kg = value);
      },
      onUnit: (value) => setState(() => unit = value),
    ),
  ),
);

void main() {
  testWidgets('steps in kg and shows the same weight in lb', (tester) async {
    await pumpZ(tester, _step());

    await tap(tester, 'More');
    expect(find.text('78.5'), findsOneWidget);
    await tap(tester, 'Less');
    await tap(tester, 'lb');
    expect(find.text('172.8'), findsOneWidget);
    expect(
      tester.widget<ZRuler>(find.byType(ZRuler)).grid,
      const StepGrid(0.2),
    );
    await tap(tester, 'kg');
    expect(find.text('78.4'), findsOneWidget);
  });

  testWidgets('switching the unit changes nothing', (tester) async {
    final changes = <double>[];
    await pumpZ(tester, _step(onKg: changes.add));

    await tap(tester, 'lb');

    expect(changes, isEmpty);
  });

  testWidgets('the ruler is read out and steps like the buttons', (
    tester,
  ) async {
    final changes = <double>[];
    await pumpZ(tester, _step(onKg: changes.add));
    final semantics = tester.ensureSemantics();

    tester.semantics.increase(find.semantics.byLabel('Body weight'));
    await tester.pumpAndSettle();
    expect(changes.last, closeTo(78.5, 1e-9));
    semantics.dispose();
  });

  testWidgets('the number follows the ruler while it rolls', (tester) async {
    final changes = <double>[];
    await pumpZ(tester, _step(onKg: changes.add));

    await flickAndCatchRolling(tester);
    final between = double.parse(rollingText(tester));
    expect(between, lessThan(changes.last));
    await tester.pumpAndSettle();

    expect(rollingText(tester), changes.last.toStringAsFixed(1));
  });

  testWidgets('a button at the end of the range is off', (tester) async {
    final changes = <double>[];
    await pumpZ(tester, _step(kg: 20, onKg: changes.add));

    await tester.tap(find.bySemanticsLabel('Less'));

    expect(changes, isEmpty);
  });

  testWidgets('targets are large enough and large text fits', (tester) async {
    await pumpZ(tester, _step());
    await expectAccessibleTargets(tester);
    await expectFitsLargeText(tester, _step(unit: WeightUnit.lb));
  });
}
