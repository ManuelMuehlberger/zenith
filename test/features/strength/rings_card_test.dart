import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/domain/strength_rings.dart';
import 'package:zenith/features/strength/rings_card.dart';
import 'package:zenith/ui/charts.dart';

import '../../helpers/redesign_checks.dart';
import '../../helpers/rings.dart';

Future<List<Muscle>> _pump(
  WidgetTester tester,
  StrengthRings rings, {
  Muscle? muscle,
  bool calm = false,
  bool dark = false,
}) async {
  final tapped = <Muscle>[];
  await pumpZ(
    tester,
    SingleChildScrollView(
      child: RingsCard(rings: rings, muscle: muscle, onMuscle: tapped.add),
    ),
    calm: calm,
    dark: dark,
  );
  return tapped;
}

RingPainter _painter(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((paint) => paint.painter)
    .whereType<RingPainter>()
    .single;

void main() {
  testWidgets('a tap on the piece of a muscle picks it', (tester) async {
    final tapped = await _pump(tester, ringWeek(RingWeek.full));
    await tester.pumpAndSettle();
    final picture = find.byWidgetPredicate(
      (w) => w is CustomPaint && w.painter is RingPainter,
    );
    final scale = tester.getSize(picture).width / RingScene.size.width;

    // Left of the middle and a little up, towards the back.
    await tester.tapAt(
      tester.getTopLeft(picture) + RingScene.pointAt(9, 50) * scale,
    );

    expect(tapped, [Muscle.back]);
  });

  testWidgets('says the chosen muscle is selected', (tester) async {
    await _pump(tester, ringWeek(RingWeek.full), muscle: Muscle.chest);
    await tester.pumpAndSettle();

    expect(
      tester.getSemantics(find.bySemanticsLabel(RegExp('^Chest, '))),
      isSemantics(isSelected: true, isButton: true),
    );
    expect(_painter(tester).only, 0);
  });

  testWidgets('the rings open once, and not with reduced motion', (
    tester,
  ) async {
    await _pump(tester, ringWeek(RingWeek.full));
    await tester.pump(const Duration(milliseconds: 100));
    expect(_painter(tester).grown.value, inExclusiveRange(0, 1));
    await tester.pumpAndSettle();
    expect(_painter(tester).grown.value, 1);

    await _pump(tester, ringFirstWeek(), calm: true);
    await tester.pump();
    expect(_painter(tester).grown.value, 1);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('lies on the ground of each appearance', (tester) async {
    await _pump(tester, ringWeek(RingWeek.full));
    await tester.pumpAndSettle();
    final light = _painter(tester).colors.ground;

    await _pump(tester, ringWeek(RingWeek.full), dark: true);
    await tester.pumpAndSettle();

    expect(_painter(tester).colors.ground, isNot(light));
  });
}
