import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/features/strength/strength_glow.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/ui/figure.dart';

import '../../helpers/redesign_checks.dart';

const _gains = {Muscle.chest: 0.1, Muscle.back: 0.5};

Future<void> _pump(
  WidgetTester tester, {
  Map<Muscle, double> gains = _gains,
  Muscle? selected,
  bool grown = true,
  ValueChanged<Muscle>? onMuscle,
}) => pumpZ(
  tester,
  SizedBox(
    width: 366,
    child: StrengthGlow(
      shape: FigureShape.male,
      gains: gains,
      selected: selected,
      grown: grown,
      onMuscle: onMuscle ?? (_) {},
    ),
  ),
);

Map<Muscle, Color> _fills(WidgetTester tester) =>
    tester.widget<BodyFigure>(find.byType(BodyFigure).first).fills;

/// The pieces of the scale below the figures.
List<Finder> _pieces(WidgetTester tester) {
  final all = find.byWidgetPredicate(
    (widget) =>
        widget is DecoratedBox &&
        widget.decoration is BoxDecoration &&
        (widget.decoration as BoxDecoration).gradient != null,
  );
  return [for (var i = 0; i < all.evaluate().length; i++) all.at(i)];
}

/// The colours at both ends of each piece.
List<List<Color>> _scale(WidgetTester tester) => [
  for (final piece in _pieces(tester))
    () {
      final box = tester.widget<DecoratedBox>(piece);
      final colors = (box.decoration as BoxDecoration).gradient!.colors;
      return [colors.first, colors.last];
    }(),
];

void main() {
  test('runs from dark to light', () {
    expect(glowColor(0, lost: true), WavePalette.loss.first);
    expect(glowColor(1, lost: true), WavePalette.loss.last);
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

  testWidgets('shows losses in steel, both sides from zero', (tester) async {
    await _pump(
      tester,
      gains: const {
        Muscle.chest: 0.4,
        Muscle.back: -0.2,
        Muscle.quads: -0.01,
        // Written as 0%, so it is no loss.
        Muscle.calves: -0.004,
      },
    );

    final fills = _fills(tester);
    expect(fills[Muscle.chest], WavePalette.glow.last);
    // Half as much lost as the other one gained.
    expect(fills[Muscle.back], WavePalette.loss[1]);
    expect(fills[Muscle.quads], glowColor(0.025, lost: true));
    expect(fills[Muscle.calves], glowColor(0.01));
    expect(find.text('−20%'), findsOneWidget);
    expect(find.text('+40%'), findsOneWidget);
    expect(_scale(tester), [
      [WavePalette.loss[1], glowColor(0.0051 / 0.4, lost: true)],
      [WavePalette.glow.first, WavePalette.glow.last],
    ]);
  });

  testWidgets('without a gain the most lost is the brightest', (tester) async {
    await _pump(tester, gains: const {Muscle.chest: -0.3, Muscle.back: -0.1});

    expect(_fills(tester), {
      Muscle.chest: WavePalette.loss.last,
      Muscle.back: WavePalette.loss.first,
    });
    expect(_scale(tester), [
      [WavePalette.loss.last, WavePalette.loss.first],
    ]);
  });

  testWidgets('a small loss keeps its piece of the scale', (tester) async {
    await _pump(tester, gains: const {Muscle.chest: 1.5, Muscle.back: -0.01});

    final pieces = _pieces(tester).map((piece) => tester.getSize(piece).width);
    expect(pieces, everyElement(greaterThanOrEqualTo(16)));
    expect(tester.takeException(), isNull);
  });
}
