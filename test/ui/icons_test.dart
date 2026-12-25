import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/icons.dart';

import '../helpers/redesign_checks.dart';

/// The paint of the first path an icon draws.
Paint paintOf(WidgetTester tester, Finder finder) {
  final custom = tester.widget<CustomPaint>(
    find.descendant(of: finder, matching: find.byType(CustomPaint)),
  );
  final canvas = TestRecordingCanvas();
  custom.painter!.paint(canvas, custom.size);
  final call = canvas.invocations.firstWhere(
    (call) => call.invocation.memberName == #drawPath,
  );
  return call.invocation.positionalArguments[1] as Paint;
}

void main() {
  testWidgets('icons keep their size and say their name', (tester) async {
    await pumpZ(
      tester,
      const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ZGlyph(ZIcon.add),
          EquipmentIcon(Equipment.cable),
          MoodFace(4),
        ],
      ),
    );

    expect(tester.getSize(find.byType(ZGlyph)), const Size(24, 24));
    expect(tester.getSize(find.byType(EquipmentIcon)), const Size(48, 48));
    expect(tester.getSize(find.byType(MoodFace)), const Size(38, 38));
    expect(find.bySemanticsLabel('Cable'), findsOneWidget);
    expect(find.bySemanticsLabel('Good'), findsOneWidget);
  });

  testWidgets('equipment is shown at 24 and clear at 20', (tester) async {
    await pumpZ(
      tester,
      const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          EquipmentIcon(Equipment.dumbbell),
          EquipmentGlyph(Equipment.cable, size: 20),
        ],
      ),
    );

    final glyphs = find.byType(EquipmentGlyph);
    expect(tester.getSize(glyphs.first), const Size(24, 24));
    expect(tester.getSize(glyphs.last), const Size(20, 20));
    expect(find.bySemanticsLabel('Dumbbell'), findsOneWidget);
  });

  test('has a word for each of the five moods', () {
    expect(
      [for (var mood = 1; mood <= 5; mood++) moodWord(mood)],
      ['Bad', 'Not great', 'Okay', 'Good', 'Great'],
    );
  });

  testWidgets('strokes are round, in the given colour and width', (
    tester,
  ) async {
    final accent = ZColors.light.accent;
    await pumpZ(
      tester,
      Column(
        children: [
          ZGlyph(ZIcon.add, color: accent),
          const ZGlyph(ZIcon.back),
          const ZGlyph(ZIcon.check, size: 18, stroke: 3),
        ],
      ),
    );

    final add = paintOf(tester, find.byType(ZGlyph).at(0));
    expect(add.color.toARGB32(), accent.toARGB32());
    expect(add.strokeWidth, 2);
    expect(add.strokeCap, StrokeCap.round);
    expect(add.strokeJoin, StrokeJoin.round);
    final back = paintOf(tester, find.byType(ZGlyph).at(1));
    expect(back.color.toARGB32(), ZColors.light.ink.toARGB32());
    expect(back.strokeWidth, closeTo(2.4, 0.001));
    expect(paintOf(tester, find.byType(ZGlyph).at(2)).strokeWidth, 3);
  });

  testWidgets('the square of an exercise can have another colour', (
    tester,
  ) async {
    const color = Color(0x80FFFFFF);
    await pumpZ(
      tester,
      const Center(child: EquipmentIcon(Equipment.cable, color: color)),
    );

    final box = tester.widget<Container>(
      find.descendant(
        of: find.byType(EquipmentIcon),
        matching: find.byType(Container),
      ),
    );
    expect((box.decoration! as BoxDecoration).color, color);
  });
}
