import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/ui/mood_mouths.dart';

import '../helpers/redesign_checks.dart';

void main() {
  test('weaves every workout into the band, column by column', () {
    final mouths = wovenMouths([for (var i = 0; i < 100; i++) i % 5 + 1], 366);

    expect(mouths, hasLength(100));
    for (final m in mouths) {
      expect(m.x, inInclusiveRange(0, 366));
      expect(m.y, inInclusiveRange(0, wovenHeight));
    }
    expect(mouths.first.x, lessThan(mouths.last.x));
    expect(wovenMouths(const [], 366), isEmpty);
  });

  test('a great mood smiles, a bad one frowns', () {
    final [bad, okay, great] = wovenMouths([1, 3, 5], 366);

    expect(bad.bend, lessThan(0));
    expect(okay.bend, 0);
    expect(great.bend, greaterThan(0));
    expect(MouthGlyph.tiltOf(5), closeTo(0.95, 0.001));
  });

  test('moves between two places', () {
    final [a, b] = wovenMouths([1, 5], 366);

    final half = Mouth.lerp(a, b, 0.5);
    expect(half.x, (a.x + b.x) / 2);
    expect(half.mood, 5);
    expect(a.faded(0.2).opacity, 0.2);
  });

  testWidgets('paints in the colour of the mood', (tester) async {
    await pumpZ(
      tester,
      const MouthGlyph(tilt: 1, color: Color(0xFF141515), size: Size(40, 28)),
    );
    expect(
      find.descendant(
        of: find.byType(MouthGlyph),
        matching: find.byType(CustomPaint),
      ),
      paints..path(color: const Color(0xFF141515)),
    );

    final mouths = wovenMouths([5], 100);
    await pumpZ(
      tester,
      CustomPaint(
        key: const Key('mouths'),
        size: const Size(100, 180),
        painter: _Paint(mouths),
      ),
    );
    expect(
      find.byKey(const Key('mouths')),
      paints..path(color: MoodPalette.mouths.last),
    );
  });

  testWidgets('a dot is 40 wide', (tester) async {
    await pumpZ(tester, const MouthDot(tilt: -1, color: Color(0xFF141515)));

    expect(tester.getSize(find.byType(MouthDot)), const Size(40, 40));
  });
}

class _Paint extends CustomPainter {
  _Paint(this.mouths);
  final List<Mouth> mouths;

  @override
  void paint(Canvas canvas, Size size) => paintMouths(canvas, mouths);

  @override
  bool shouldRepaint(_Paint old) => false;
}
