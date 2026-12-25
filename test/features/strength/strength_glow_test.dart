import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/features/strength/strength_glow.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/ui/figure.dart';

import '../../helpers/redesign_checks.dart';

const _gains = {Muscle.chest: 0.1, Muscle.back: 0.5};

Future<void> _pump(
  WidgetTester tester, {
  Muscle? selected,
  bool grown = true,
  ValueChanged<Muscle>? onMuscle,
}) => pumpZ(
  tester,
  SizedBox(
    width: 366,
    child: StrengthGlow(
      shape: FigureShape.male,
      gains: _gains,
      selected: selected,
      grown: grown,
      onMuscle: onMuscle ?? (_) {},
    ),
  ),
);

Map<Muscle, Color> _fills(WidgetTester tester) =>
    tester.widget<BodyFigure>(find.byType(BodyFigure).first).fills;

void main() {
  test('runs from dark to light', () {
    expect(glowColor(0), WavePalette.glow.first);
    expect(glowColor(0.5), WavePalette.glow[1]);
    expect(glowColor(1), WavePalette.glow.last);
  });

  testWidgets('lights each muscle by its gain, with a scale', (tester) async {
    await _pump(tester);

    expect(_fills(tester), {
      Muscle.chest: WavePalette.glow.first,
      Muscle.back: WavePalette.glow.last,
    });
    expect(find.text('+10%'), findsOneWidget);
    expect(find.text('+50%'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Front of the body, Chest +10%, Back +50%'),
      findsOneWidget,
    );
  });

  testWidgets('lights the chosen muscle alone and taps only those with data', (
    tester,
  ) async {
    final tapped = <Muscle>[];
    await _pump(tester, selected: Muscle.back, onMuscle: tapped.add);
    expect(_fills(tester).keys, [Muscle.back]);
    expect(find.text('+50%'), findsNothing);

    final figure = tester.widget<BodyFigure>(find.byType(BodyFigure).first);
    figure.onTap!(Muscle.calves);
    figure.onTap!(Muscle.chest);
    expect(tapped, [Muscle.chest]);
  });

  testWidgets('is one colour before anything grew', (tester) async {
    await _pump(tester, grown: false);

    expect(_fills(tester).values.toSet(), {WavePalette.ranked.first});
  });
}
