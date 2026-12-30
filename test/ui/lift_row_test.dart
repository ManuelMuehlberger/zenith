import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/ui/lift_row.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/icons.dart';

import '../helpers/contrast.dart';
import '../helpers/dark.dart';
import '../helpers/redesign_checks.dart';

Future<void> _pump(
  WidgetTester tester, {
  bool? highlighted,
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
    highlighted: highlighted,
    arrow: arrow,
    onTap: onTap ?? () {},
  ),
  size: const Size(360, 780),
  textScale: textScale,
);

void main() {
  testWidgets('leaves no gap for a missing detail', (tester) async {
    await pumpZ(
      tester,
      LiftRow(name: 'Fly', detail: '', value: '24 kg', onTap: () {}),
      size: const Size(360, 780),
      textScale: 2,
    );

    expect(
      tester.getTopLeft(find.text('24 kg')).dx,
      tester.getTopLeft(find.text('Fly')).dx,
    );
  });

  testWidgets('is one button of 52 that reads its values', (tester) async {
    var taps = 0;
    await _pump(tester, onTap: () => taps++);

    await tester.tap(find.bySemanticsLabel('Face pull, 26 to 30 kg, +17%'));

    expect(taps, 1);
    expect(tester.getSize(find.byType(LiftRow)).height, 52);
    expect(find.byType(ZGlyph), findsOneWidget);
    await expectAccessibleTargets(tester);
  });

  testWidgets('uses the room of the arrow without one', (tester) async {
    await _pump(tester);
    final left = tester.getTopLeft(find.text('+17%')).dx;

    await _pump(tester, arrow: false, highlighted: true);

    expect(find.byType(ZGlyph), findsNothing);
    expect(tester.getTopLeft(find.text('+17%')).dx, greaterThan(left));
  });

  testWidgets('moves the numbers below the name with large text', (
    tester,
  ) async {
    await _pump(
      tester,
      textScale: 2,
      highlighted: true,
      name: 'Single arm cable lateral raise with a very long name',
    );

    expect(tester.takeException(), isNull);
    expect(
      tester.getTopLeft(find.text('+17%')).dy,
      greaterThan(tester.getTopLeft(find.textContaining('Single')).dy),
    );
  });

  testWidgets('a long name does not touch the numbers', (tester) async {
    await _pump(tester, name: 'Seated Dumbbell Shoulder Press With Pause');

    expect(
      tester.getTopLeft(find.text('26 to 30 kg')).dx -
          tester.getTopRight(find.textContaining('Seated')).dx,
      greaterThanOrEqualTo(12),
    );
  });

  testWidgets('a chosen row reads on its ground in dark', (tester) async {
    await pumpZ(
      tester,
      inDark(
        LiftRow(
          name: 'Face pull',
          detail: '26 to 30 kg',
          value: '+17%',
          highlighted: true,
          onTap: () {},
        ),
      ),
    );

    for (final text in ['Face pull', '26 to 30 kg', '+17%']) {
      final color = tester.widget<Text>(find.text(text)).style!.color!;
      expect(
        contrastOf(color, ZColors.dark.peach),
        greaterThan(4.5),
        reason: text,
      );
    }
  });

  testWidgets('can say more to a screen reader than it shows', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpZ(
      tester,
      LiftRow(
        name: 'Fly',
        detail: '24 kg',
        value: '9 Dec',
        spoken: 'last on 9 December',
        onTap: () {},
      ),
    );

    expect(
      find.bySemanticsLabel('Fly, 24 kg, last on 9 December'),
      findsOneWidget,
    );
    semantics.dispose();
  });
}
