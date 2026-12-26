import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/domain/strength_waves.dart';
import 'package:zenith/features/strength/strength_legend.dart';
import 'package:zenith/features/strength/wave_scene.dart';
import 'package:zenith/theme/palettes.dart';

import '../../helpers/dark.dart';
import '../../helpers/redesign_checks.dart';
import 'strength_harness.dart';

Future<List<String>> _pump(
  WidgetTester tester, {
  double width = 366,
  double textScale = 1,
  bool chosen = false,
  Brightness brightness = Brightness.light,
}) async {
  final list = [strength('Bench press', percent: 40), strength('Row')];
  final model = WaveModel(
    all: list,
    span: WaveSpan(list, Timeframe.all, today),
    tones: WaveTones.light,
    overallOnly: chosen,
  );
  final taps = <String>[];
  await pumpZ(
    tester,
    SizedBox(
      width: width,
      child: inDark(
        ColoredBox(
          color: WaveTones.dark.ground,
          child: StrengthLegend(
            model: model,
            day: today,
            unit: WeightUnit.kg,
            onOverall: () => taps.add('overall'),
            onExercise: taps.add,
          ),
        ),
        dark: brightness == Brightness.dark,
      ),
    ),
    textScale: textScale,
  );
  return taps;
}

void main() {
  testWidgets('has Overall first and each wave with its gain', (tester) async {
    final taps = await _pump(tester);

    await tester.tap(find.bySemanticsLabel('Overall, +25%'));
    await tester.tap(find.bySemanticsLabel('Bench press, +40%'));
    expect(taps, ['overall', 'Bench press']);
    expect(
      tester.getTopLeft(find.text('Bench press')).dy,
      tester.getTopLeft(find.text('Overall')).dy,
    );
    await expectAccessibleTargets(tester);
  });

  testWidgets('puts the gain below the name when narrow', (tester) async {
    await _pump(tester, width: 296);

    expect(
      tester.getTopLeft(find.text('+40%')).dy,
      greaterThan(tester.getTopLeft(find.text('Bench press')).dy),
    );
  });

  testWidgets('has one column with large text', (tester) async {
    await _pump(tester, textScale: 2);

    expect(tester.takeException(), isNull);
    expect(
      tester.getTopLeft(find.text('Bench press')).dy,
      greaterThan(tester.getTopLeft(find.text('Overall')).dy),
    );
  });

  testWidgets('the chosen Overall reads in dark', (tester) async {
    await _pump(tester, chosen: true, brightness: Brightness.dark);

    expect(groundsOf(tester, find.text('Overall')), [WaveTones.dark.chosen]);
    expectTextsRead(tester, find.byType(StrengthLegend));
  });
}
