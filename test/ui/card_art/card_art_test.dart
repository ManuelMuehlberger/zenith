import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/ui/card_art/card_art.dart';
import 'package:zenith/ui/card_art/next_set.dart';

import '../../helpers/redesign_checks.dart';
import 'card_harness.dart';

void main() {
  Finder paintOf(Type part) => find.descendant(
    of: find.byType(part),
    matching: find.byType(CustomPaint),
  );

  testWidgets('it fills its room and paints again for a swipe only', (
    tester,
  ) async {
    final swipe = ValueNotifier<double>(0);
    addTearDown(swipe.dispose);
    Widget art({NextSet? next}) => SizedBox.fromSize(
      size: cardSize,
      child: CardArt(cover(CoverStyle.mosaic), next: next, swipe: swipe),
    );
    await pumpZ(tester, art());
    expect(tester.getSize(paintOf(CardArt)), cardSize);
    final render = tester.renderObject(paintOf(CardArt));
    expect(render.debugNeedsPaint, isFalse);

    swipe.value = 0.5;
    expect(render.debugNeedsPaint, isTrue);
    await tester.pump();

    final whole = tester.widget<CustomPaint>(paintOf(CardArt)).painter!;
    await pumpZ(
      tester,
      art(next: const NextSet(family: CoverFamily.arms, done: 0, sets: 2)),
    );
    final close = tester.widget<CustomPaint>(paintOf(CardArt)).painter!;
    expect(close.shouldRepaint(whole), isTrue);
  });

  testWidgets('the pictures grow with the card', (tester) async {
    await pumpZ(
      tester,
      const SizedBox(
        width: 161,
        height: 119,
        child: CardSea(color: CoverColor.night, y: 100),
      ),
    );
    final painter = tester.widget<CustomPaint>(paintOf(CardSea)).painter!;
    final canvas = TestRecordingCanvas();
    painter.paint(canvas, const Size(161, 119));
    final scale = canvas.invocations.firstWhere(
      (call) => call.invocation.memberName == #scale,
    );
    expect(scale.invocation.positionalArguments.first, 0.5);
    // Nothing to draw before there is room.
    painter.paint(canvas, Size.zero);
  });

  testWidgets('a missing own picture shows the drawn cover', (tester) async {
    await pumpZ(
      tester,
      SizedBox.fromSize(
        size: cardSize,
        child: const CardArt(
          CoverSpec(
            style: CoverStyle.rings,
            color: CoverColor.peach,
            image: 'gone.jpg',
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(paintOf(CardArt), findsOneWidget);
  });

  testWidgets('the light paints again when the cover moves', (tester) async {
    CustomPainter painter() =>
        tester.widget<CustomPaint>(paintOf(CardGlow)).painter!;
    Future<void> at(double y) => pumpZ(
      tester,
      SizedBox.fromSize(
        size: cardSize,
        child: CardGlow(
          color: CoverColor.steel,
          center: Offset(161, y),
          radius: 58,
        ),
      ),
    );
    await at(80);
    final before = painter();
    await at(80);
    expect(painter().shouldRepaint(before), isFalse);
    await at(90);
    expect(painter().shouldRepaint(before), isTrue);
  });
}
