import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/strength_waves.dart';
import 'package:zenith/features/strength/wave_painter.dart';
import 'package:zenith/features/strength/wave_scene.dart';
import 'package:zenith/features/strength/waves_graph.dart';
import 'package:zenith/theme/palettes.dart';

import '../../helpers/redesign_checks.dart';
import 'strength_harness.dart';

final _list = [strength('a', percent: 40), strength('b')];

WaveModel _model({String? picked}) => WaveModel(
  all: _list,
  span: WaveSpan(_list, Timeframe.all, today),
  tones: WaveTones.light,
  picked: picked,
);

Future<void> _pump(
  WidgetTester tester,
  WaveModel model, {
  ValueChanged<double>? onNow,
  ValueChanged<Offset>? onTapAt,
  bool calm = false,
  double now = 1,
}) => pumpZ(
  tester,
  SizedBox(
    width: 366,
    child: WavesGraph(
      model: model,
      height: WaveLayout.graphHeight,
      now: now,
      onNow: onNow,
      dates: const [(x: 18, text: 'Then', align: 0)],
      ends: null,
      label: 'Picture',
      value: (value) => '${(value * 100).round()}',
      onTapAt: onTapAt ?? (_) {},
    ),
  ),
  calm: calm,
);

WavePainter _painter(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((paint) => paint.painter)
    .whereType<WavePainter>()
    .single;

void main() {
  testWidgets('reports a tap in the units of the card', (tester) async {
    Offset? at;
    await _pump(tester, _model(), onTapAt: (value) => at = value);

    await tester.tapAt(
      tester.getTopLeft(find.byType(WavesGraph)) + const Offset(183, 10),
    );

    expect(at, const Offset(183, WaveLayout.graphTop + 10));
  });

  testWidgets('drags back in time and returns when let go', (tester) async {
    final seen = <double>[];
    await _pump(tester, _model(), onNow: seen.add);

    final left = tester.getTopLeft(find.byType(WavesGraph));
    final gesture = await tester.startGesture(left + const Offset(300, 40));
    await gesture.moveBy(const Offset(-60, 0));
    await gesture.moveBy(const Offset(-57, 0));
    expect(seen.last, closeTo(0.5, 0.01));

    await gesture.up();
    await tester.pumpAndSettle();
    expect(seen.last, 1);
  });

  testWidgets('steps through time with a screen reader', (tester) async {
    final semantics = tester.ensureSemantics();
    final seen = <double>[];
    await _pump(tester, _model(), onNow: seen.add);

    tester.semantics.decrease(find.semantics.byLabel('Picture'));

    expect(seen.single, closeTo(11 / 12, 1e-9));
    semantics.dispose();
  });

  testWidgets('glides to another state, at once when calm', (tester) async {
    for (final calm in [false, true]) {
      await _pump(tester, _model(), calm: calm);
      await _pump(tester, _model(picked: 'b'), calm: calm);
      await tester.pump(const Duration(milliseconds: 100));

      expect(tester.hasRunningAnimations, !calm);
      await tester.pumpAndSettle();
      expect(_painter(tester).scene.lines.keys, ['b']);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('paints again only when something changed', (tester) async {
    await _pump(tester, _model(), now: 0.5);
    final painter = _painter(tester);

    expect(painter.shouldRepaint(painter), isFalse);
    expect(
      painter.shouldRepaint(
        WavePainter(
          scene: painter.scene,
          tones: WaveTones.light,
          now: 1,
          details: 1,
          dates: painter.dates,
          scaler: painter.scaler,
        ),
      ),
      isTrue,
    );
  });
}
