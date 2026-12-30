import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/ui/controls.dart';

import '../../helpers/redesign_checks.dart';

void main() {
  testWidgets('the control is beside the name, below it when wide', (
    tester,
  ) async {
    Future<void> pump(double wide, {bool line = true}) => pumpZ(
      tester,
      SizedBox(
        width: wide,
        child: ZSettingLine(
          title: 'Highest level',
          line: line,
          child: const SizedBox(width: 180, height: 44),
        ),
      ),
    );
    Finder box() =>
        find.byWidgetPredicate((w) => w is SizedBox && w.width == 180);

    await pump(350);
    expect(
      tester.getCenter(box()).dy,
      closeTo(tester.getCenter(find.text('Highest level')).dy, 1),
    );
    await pump(200, line: false);
    expect(
      tester.getTopLeft(box()).dy,
      greaterThan(tester.getBottomLeft(find.text('Highest level')).dy),
    );
  });

  testWidgets('a long name breaks into lines to stay beside the control', (
    tester,
  ) async {
    Future<(Rect, Rect)> pump(double wide, {double? beside = 180}) async {
      await pumpZ(
        tester,
        SizedBox(
          width: wide,
          child: ZSettingLine(
            title: 'Rest between sets',
            beside: beside,
            child: const SizedBox(key: Key('control'), width: 180, height: 44),
          ),
        ),
      );
      return (
        tester.getRect(find.text('Rest between sets')),
        tester.getRect(find.byKey(const Key('control'))),
      );
    }

    var (name, control) = await pump(290);
    expect(control.left, greaterThan(name.right));
    expect(control.center.dy, closeTo(name.center.dy, 1));
    final lines = name.height;

    // Not asked to, it keeps its line and the control goes below.
    (name, control) = await pump(290, beside: null);
    expect(control.top, greaterThan(name.bottom));
    expect(name.height, lessThan(lines));

    // Nor where a word would break.
    (name, control) = await pump(220);
    expect(control.top, greaterThan(name.bottom));
  });
}
