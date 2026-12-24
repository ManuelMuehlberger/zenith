import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/features/volume/muscle_row.dart';
import 'package:zenith/features/volume/muscle_strip.dart';
import 'package:zenith/ui/charts.dart';

import '../../helpers/redesign_checks.dart';

Future<void> _pump(
  WidgetTester tester, {
  UsualRange? usual,
  VoidCallback? onTap,
  bool selected = false,
  MuscleStrip? strip,
}) => pumpZ(
  tester,
  MuscleRow(
    muscle: Muscle.core,
    sets: VolumeAmount(
      value: 1.5,
      usual: usual,
      verdict: usual == null ? UsualVerdict.noComparison : UsualVerdict.less,
    ),
    max: 10,
    selected: selected,
    onTap: onTap ?? () {},
    strip: strip,
  ),
);

void main() {
  testWidgets('reads muscle, sets and verdict as one button', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, usual: const UsualRange(2, 4), selected: true);

    expect(
      tester.getSemantics(find.bySemanticsLabel(RegExp('^Core'))),
      isSemantics(
        label: 'Core, 1.5 sets. Less than usual',
        isButton: true,
        isSelected: true,
      ),
    );
    semantics.dispose();
  });

  testWidgets('leaves the verdict out without a comparison', (tester) async {
    await _pump(tester);

    expect(find.bySemanticsLabel('Core, 1.5 sets'), findsOneWidget);
    expect(find.text('1.5'), findsOneWidget);
  });

  testWidgets('is tapped as a whole', (tester) async {
    var taps = 0;
    await _pump(tester, onTap: () => taps++);

    await tester.tap(find.text('Core'));

    expect(taps, 1);
    await expectAccessibleTargets(tester);
  });

  testWidgets('shows its weeks as a strip and says them', (tester) async {
    await _pump(tester, strip: const MuscleStrip(values: [0, 1, 2], max: 2));

    expect(find.byType(MuscleStrip), findsOneWidget);
    expect(find.byType(UsualGauge), findsNothing);
    expect(
      find.bySemanticsLabel('Core, 1.5 sets, trained in 2 of 3 weeks'),
      findsOneWidget,
    );
  });
}
