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
}
