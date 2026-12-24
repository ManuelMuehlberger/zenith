import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/strength/lift_row.dart';
import 'package:zenith/ui/icons.dart';

import '../../helpers/redesign_checks.dart';

Future<void> _pump(
  WidgetTester tester, {
  bool? chosen,
  bool arrow = true,
  VoidCallback? onTap,
  double textScale = 1,
  String name = 'Face pull',
}) => pumpZ(
  tester,
  LiftRow(
    name: name,
    detail: '26 to 30 kg',
    value: '+17%',
    chosen: chosen,
    arrow: arrow,
    onTap: onTap ?? () {},
  ),
  size: const Size(360, 780),
  textScale: textScale,
);

void main() {
  testWidgets('is one button of 52 that reads its values', (tester) async {
    var taps = 0;
    await _pump(tester, onTap: () => taps++);

    await tester.tap(find.bySemanticsLabel('Face pull, 26 to 30 kg, +17%'));

    expect(taps, 1);
    expect(tester.getSize(find.byType(LiftRow)).height, 52);
    expect(find.byType(ZGlyph), findsOneWidget);
    await expectAccessibleTargets(tester);
  });

  testWidgets('keeps the values in line without an arrow', (tester) async {
    await _pump(tester);
    final left = tester.getTopLeft(find.text('+17%'));

    await _pump(tester, arrow: false, chosen: false);

    expect(find.byType(ZGlyph), findsNothing);
    expect(tester.getTopLeft(find.text('+17%')), left);
  });

  testWidgets('moves the numbers below the name with large text', (
    tester,
  ) async {
    await _pump(
      tester,
      textScale: 2,
      chosen: true,
      name: 'Single arm cable lateral raise with a very long name',
    );

    expect(tester.takeException(), isNull);
    expect(
      tester.getTopLeft(find.text('+17%')).dy,
      greaterThan(tester.getTopLeft(find.textContaining('Single')).dy),
    );
  });
}
