import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/features/strength/strength_figures.dart';
import 'package:zenith/ui/controls.dart';
import 'package:zenith/ui/figure.dart';

import '../../helpers/redesign_checks.dart';

Future<void> _pump(
  WidgetTester tester, {
  Muscle? selected,
  ValueChanged<Muscle>? onFigure,
  ValueChanged<Muscle?>? onChip,
}) => pumpZ(
  tester,
  StrengthFigures(
    shape: FigureShape.male,
    withData: const {Muscle.chest, Muscle.quads},
    selected: selected,
    onFigure: onFigure ?? (_) {},
    onChip: onChip ?? (_) {},
  ),
);

List<BodyFigure> _figures(WidgetTester tester) =>
    tester.widgetList<BodyFigure>(find.byType(BodyFigure)).toList();

List<String> _chips(WidgetTester tester) => [
  for (final chip in tester.widgetList<ZChip>(find.byType(ZChip))) chip.label,
];

void main() {
  testWidgets('lights all muscles with data on both sides', (tester) async {
    await _pump(tester);

    final [front, back] = _figures(tester);
    expect((front.side, back.side), (FigureSide.front, FigureSide.back));
    expect(front.tones.keys, {Muscle.chest, Muscle.quads});
    expect(front.semanticLabel, 'Front of the body: Chest, Quads');
    expect(_chips(tester), ['All', 'Chest', 'Quads']);
  });

  testWidgets('lights the chosen muscle alone, also without data', (
    tester,
  ) async {
    await _pump(tester, selected: Muscle.calves);

    expect(_figures(tester).first.tones.keys, {Muscle.calves});
    expect(_chips(tester), ['All', 'Chest', 'Quads', 'Calves']);
  });

  testWidgets('tells which muscle and chip were tapped', (tester) async {
    Muscle? tapped;
    Muscle? chip = Muscle.core;
    await _pump(
      tester,
      onFigure: (muscle) => tapped = muscle,
      onChip: (muscle) => chip = muscle,
    );

    await tester.tap(find.text('Quads'));
    expect(chip, Muscle.quads);
    await tester.tap(find.text('All'));
    expect(chip, isNull);
    final front = find.byType(BodyFigure).first;
    final at = tester.getRect(front);
    // The left pectoral.
    await tester.tapAt(at.topLeft + Offset(at.width * 0.42, at.height * 0.24));
    expect(tapped, Muscle.chest);
  });
}
