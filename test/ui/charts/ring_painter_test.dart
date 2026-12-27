import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/strength_rings.dart';
import 'package:zenith/ui/charts.dart';

import '../../helpers/rings.dart';

const RingColors _colors = (
  ground: Color(0xFF000000),
  accent: Color(0xFFFF0000),
  best: Color(0xFFFFFFFF),
  jump: Color(0xFFFFFF00),
);

RingPainter _painter(RingScene scene, {int? only}) => RingPainter(
  scene: scene,
  view: Offset.zero & RingScene.size,
  colors: _colors,
  only: only,
);

void main() {
  test('repaints for another scene or muscle only', () {
    final scene = RingScene.of(ringWeek(RingWeek.full));

    expect(_painter(scene).shouldRepaint(_painter(scene)), isFalse);
    expect(_painter(scene, only: 1).shouldRepaint(_painter(scene)), isTrue);
    expect(
      _painter(RingScene.example()).shouldRepaint(_painter(scene)),
      isTrue,
    );
  });

  testWidgets('draws every state and every dot', (tester) async {
    for (final data in [
      ringWeek(RingWeek.jump),
      ringFirstWeek(),
      ringsUntrained(),
      ringsHuge(),
    ]) {
      await tester.pumpWidget(
        CustomPaint(painter: _painter(RingScene.of(data), only: 2)),
      );
      expect(tester.takeException(), isNull);
    }
    for (final dot in RingDot.values) {
      await tester.pumpWidget(
        Center(
          child: CustomPaint(
            size: const Size.square(22),
            painter: RingDotPainter(dot, _colors),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    }
  });
}
