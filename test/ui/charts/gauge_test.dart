import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/ui/charts/gauge.dart';

import '../../helpers/redesign_checks.dart';

Future<void> _show(WidgetTester tester, UsualGauge gauge) =>
    pumpZ(tester, SizedBox(width: 100, child: gauge));

Finder get _paint => find.descendant(
  of: find.byType(UsualGauge),
  matching: find.byType(CustomPaint),
);

RRect _box(Rect rect, double corner) =>
    RRect.fromRectAndRadius(rect, Radius.circular(corner));

void main() {
  testWidgets('track, usual amount and marker', (tester) async {
    await _show(
      tester,
      const UsualGauge(value: 50, max: 100, usual: UsualRange(20, 60)),
    );

    expect(
      _paint,
      paints
        ..rrect(rrect: _box(const Rect.fromLTWH(0, 7, 100, 4), 2))
        ..rrect(
          rrect: _box(const Rect.fromLTWH(20, 3, 40, 12), 4),
          color: ChartTones.light.usual,
        )
        ..rrect()
        ..rrect(rrect: _box(const Rect.fromLTWH(46, 0, 8, 18), 3)),
    );
  });

  testWidgets('nothing trained anywhere puts the marker at the start', (
    tester,
  ) async {
    await _show(tester, const UsualGauge(value: 0, max: 0));

    expect(
      _paint,
      paints
        ..rrect()
        ..rrect()
        ..rrect(rrect: _box(const Rect.fromLTWH(-4, 0, 8, 18), 3)),
    );
  });

  testWidgets('follows a change of appearance', (tester) async {
    for (final (dark, tones) in [
      (false, ChartTones.light),
      (true, ChartTones.dark),
    ]) {
      await pumpZ(
        tester,
        const UsualGauge(value: 50, max: 100, usual: UsualRange(20, 60)),
        dark: dark,
      );
      await tester.pumpAndSettle();

      expect(
        _paint,
        paints
          ..rrect(color: tones.track)
          ..rrect(color: tones.usual),
      );
    }
  });
}
