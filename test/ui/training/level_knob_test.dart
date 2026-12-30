import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/ui/training/level_knob.dart';
import 'package:zenith/ui/training/level_knob_scene.dart';

import '../../helpers/redesign_checks.dart';
import 'parent.dart';

class _Parent extends StatefulWidget {
  const _Parent(this.level, {this.highest = 20});
  final int level;
  final int highest;

  @override
  State<_Parent> createState() => _ParentState();
}

class _ParentState extends State<_Parent> {
  late int level = widget.level;
  late int highest = widget.highest;
  final picked = <int>[];

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: ZLevelKnob(
        level: level,
        highest: highest,
        onChanged: (next) {
          picked.add(next);
          setState(() => level = next);
        },
      ),
    ),
  );
}

_ParentState _state(WidgetTester tester) =>
    tester.state<_ParentState>(find.byType(_Parent));

LevelKnobScene _scene(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((paint) => paint.painter)
    .whereType<LevelKnobScene>()
    .single;

final _paint = find.byWidgetPredicate(
  (w) => w is CustomPaint && w.painter is LevelKnobScene,
);

/// Where [inside] the drawing lies on the screen.
Offset _screen(WidgetTester tester, Offset inside) {
  final box = tester.getRect(_paint);
  final scene = _scene(tester);
  final scale = scene.scaleIn(box.size);
  final start = box.center - Offset(195, scene.height / 2) * scale;
  return start + inside * scale;
}

/// Turns around the knob from the direction of one level to that of another.
Future<void> _turn(WidgetTester tester, int from, int to) async {
  final scene = _scene(tester);
  final way = to > from ? 1 : -1;
  final finger = await tester.startGesture(_screen(tester, scene.markAt(from)));
  for (var level = from + way; level != to + way; level += way) {
    await finger.moveTo(_screen(tester, scene.markAt(level)));
    await tester.pump(const Duration(milliseconds: 40));
  }
  await finger.up();
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('turns with the finger and rests on a level', (tester) async {
    await pumpZ(tester, const _Parent(8));
    final ticks = countTicks(tester);

    await _turn(tester, 8, 13);

    expect(_state(tester).level, 13);
    expect(_state(tester).picked, [9, 10, 11, 12, 13]);
    expect(ticks, hasLength(5));
    expect(_scene(tester).at(), 13);
    // The sheet around it did not scroll.
    expect(find.text('13'), findsOneWidget);
  });

  testWidgets('stops at both ends and turns back at once', (tester) async {
    await pumpZ(tester, const _Parent(18));

    await _turn(tester, 18, 20);
    final scene = _scene(tester);
    final finger = await tester.startGesture(_screen(tester, scene.markAt(20)));
    // Past the end, into the gap at the bottom.
    await finger.moveTo(_screen(tester, scene.centre + const Offset(30, 100)));
    expect(_state(tester).level, 20);
    await finger.moveTo(_screen(tester, scene.centre + const Offset(70, 80)));
    await finger.up();
    await tester.pumpAndSettle();

    expect(_state(tester).level, lessThan(20));
  });

  testWidgets('a tap on a mark goes there, one on the knob does nothing', (
    tester,
  ) async {
    await pumpZ(tester, const _Parent(8));

    await tester.tapAt(_screen(tester, _scene(tester).markAt(15)));
    await tester.pumpAndSettle();
    expect(_state(tester).level, 15);
    expect(_scene(tester).at(), 15);

    await tester.tapAt(_screen(tester, _scene(tester).centre));
    await tester.pumpAndSettle();
    expect(_state(tester).picked, [15]);
  });

  testWidgets('a level above the highest stays and ends the way', (
    tester,
  ) async {
    await pumpZ(tester, const _Parent(25));

    expect(_scene(tester).top, 25);
    expect(_state(tester).picked, isEmpty);
    await tester.tapAt(_screen(tester, _scene(tester).markAt(10)));
    await tester.pumpAndSettle();
    // The marks do not move while it is open.
    expect(_scene(tester).top, 25);

    _state(tester).setState(() => _state(tester).highest = 30);
    await tester.pump();
    expect((_scene(tester).top, _scene(tester).at()), (30, 10));
  });

  testWidgets('a finger that is taken away leaves a whole level', (
    tester,
  ) async {
    await pumpZ(tester, const _Parent(8));
    final scene = _scene(tester);
    final finger = await tester.startGesture(_screen(tester, scene.markAt(8)));
    await finger.moveTo(
      _screen(tester, (scene.markAt(9) + scene.markAt(10)) / 2),
    );
    await finger.cancel();
    await tester.pumpAndSettle();

    expect(_scene(tester).at(), _state(tester).level);
  });

  testWidgets('is a slider for a screen reader', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpZ(tester, const _Parent(0, highest: 10));
    final knob = find.semantics.byLabel('Level knob');
    SemanticsData data() => tester
        .getSemantics(find.bySemanticsLabel('Level knob'))
        .getSemanticsData();

    expect(data().value, 'none');
    expect(data().flagsCollection.isSlider, isTrue);
    expect(find.text('–'), findsOneWidget);
    expect(_scene(tester).lit(), isFalse);

    tester.semantics.increase(knob);
    await tester.pumpAndSettle();
    tester.semantics.increase(knob);
    await tester.pumpAndSettle();
    tester.semantics.decrease(knob);
    await tester.pumpAndSettle();
    tester.semantics.decrease(knob);
    await tester.pumpAndSettle();

    expect(_state(tester).picked, [1, 2, 1]);
    expect((data().value, data().increasedValue), ('level 1', 'level 2'));
    semantics.dispose();
  });

  testWidgets('goes at once with reduced motion', (tester) async {
    await pumpZ(tester, const _Parent(8), calm: true);

    await tester.tapAt(_screen(tester, _scene(tester).markAt(15)));
    await tester.pump();

    expect(_scene(tester).at(), 15);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('fits 200% text on a small phone', (tester) async {
    await pumpZ(
      tester,
      const _Parent(8, highest: 40),
      size: const Size(360, 640),
      textScale: 2,
    );

    expect(tester.takeException(), isNull);
  });
}
