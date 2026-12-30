import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/features/volume/muscle_row.dart';
import 'package:zenith/features/volume/muscle_strip.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/charts.dart';

import '../../helpers/contrast.dart';
import '../../helpers/dark.dart';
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
    reps: VolumeAmount(
      value: 12.4,
      usual: usual,
      verdict: usual == null ? UsualVerdict.noComparison : UsualVerdict.less,
    ),
    max: 100,
    selected: selected,
    onTap: onTap ?? () {},
    strip: strip,
  ),
);

void main() {
  testWidgets('reads muscle, reps and verdict as one button', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, usual: const UsualRange(20, 40), selected: true);

    expect(
      tester.getSemantics(find.bySemanticsLabel(RegExp('^Core'))),
      isSemantics(
        label: 'Core, 12 reps. Less than usual',
        isButton: true,
        isSelected: true,
      ),
    );
    semantics.dispose();
  });

  testWidgets('leaves the verdict out without a comparison', (tester) async {
    await _pump(tester);

    expect(find.bySemanticsLabel('Core, 12 reps'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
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
      find.bySemanticsLabel('Core, 12 reps, trained in 2 of 3 weeks'),
      findsOneWidget,
    );
  });

  testWidgets('a chosen row is lighter than the dark card', (tester) async {
    await pumpZ(
      tester,
      inDark(
        MuscleRow(
          muscle: Muscle.core,
          reps: const VolumeAmount(
            value: 12.4,
            verdict: UsualVerdict.noComparison,
          ),
          max: 100,
          selected: true,
          onTap: () {},
        ),
      ),
    );

    final ground = groundsOf(tester, find.text('Core')).single;
    expect(
      ground.computeLuminance(),
      greaterThan(ZColors.dark.card.computeLuminance()),
    );
    expect(contrastOf(ground, ZColors.dark.card), greaterThan(1.2));
    expectTextsRead(tester, find.byType(MuscleRow));
  });

  testWidgets('a part says its muscle, without a tap it is no button', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    const reps = VolumeAmount(
      value: 62,
      usual: UsualRange(40, 56),
      verdict: UsualVerdict.more,
    );
    var taps = 0;
    await pumpZ(
      tester,
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PartRow(
            name: 'Front',
            spoken: 'Front shoulders',
            muscle: Muscle.shoulders,
            reps: reps,
            max: 100,
            selected: true,
            onTap: () => taps++,
          ),
          const PartRow(
            name: 'Your own exercises',
            spoken: 'Your own exercises',
            muscle: Muscle.back,
            reps: reps,
            max: 100,
          ),
        ],
      ),
    );

    expect(find.text('Front'), findsOneWidget);
    const label =
        'Front shoulders, 62 reps, more than usual, part of shoulders';
    expect(
      tester.getSemantics(find.bySemanticsLabel(label)),
      isSemantics(isButton: true, isSelected: true),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel(RegExp('^Your own exercises'))),
      isSemantics(isButton: false),
    );
    await tester.tap(find.text('Front'));
    expect(taps, 1);
    semantics.dispose();
  });
}
