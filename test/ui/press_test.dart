import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/controls.dart';
import 'package:zenith/ui/navigation.dart';
import 'package:zenith/ui/press.dart';

import '../helpers/redesign_checks.dart';

double _scale(WidgetTester tester) =>
    tester.widget<AnimatedScale>(find.byType(AnimatedScale).first).scale;

void main() {
  testWidgets('a button shrinks while pressed, at once when calm', (
    tester,
  ) async {
    for (final calm in [false, true]) {
      await pumpZ(tester, ZButton('Done', onPressed: () {}), calm: calm);
      final press = await tester.startGesture(
        tester.getCenter(find.text('Done')),
      );
      await tester.pump(const Duration(milliseconds: 150));
      expect(_scale(tester), 0.95);
      expect(
        tester.widget<AnimatedScale>(find.byType(AnimatedScale)).duration,
        calm ? Duration.zero : ZMotion.press,
      );
      await press.up();
      await tester.pumpAndSettle();
      expect(_scale(tester), 1);
    }
  });

  testWidgets('a still press tells its builder and does not shrink', (
    tester,
  ) async {
    await pumpZ(
      tester,
      ZPress.still(
        onTap: () {},
        builder: (focused, pressed) => Text(pressed ? 'Down' : 'Up'),
      ),
    );

    final press = await tester.startGesture(tester.getCenter(find.text('Up')));
    await tester.pump(const Duration(milliseconds: 150));

    expect(find.text('Down'), findsOneWidget);
    expect(find.byType(AnimatedScale), findsNothing);
    await press.up();
    await tester.pump();
    expect(find.text('Up'), findsOneWidget);
  });

  testWidgets('what opens in place says whether it is open', (tester) async {
    final semantics = tester.ensureSemantics();
    for (final open in [false, true]) {
      await pumpZ(
        tester,
        ZTap(
          label: 'Set 3',
          expanded: open,
          corner: 0,
          onTap: () {},
          child: const SizedBox.square(dimension: 44),
        ),
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('Set 3')),
        isSemantics(hasExpandedState: true, isExpanded: open),
      );
    }
    semantics.dispose();
  });

  testWidgets('a button is its own node beside text', (tester) async {
    await pumpZ(
      tester,
      Column(
        children: [
          const Text('Title'),
          ZTap(label: 'Go on', onTap: () {}, corner: 8, child: const Text('x')),
        ],
      ),
    );

    expect(tester.getSemantics(find.bySemanticsLabel('Go on')).label, 'Go on');
  });

  testWidgets('keyboard focus draws a ring and presses', (tester) async {
    var pressed = 0;
    await pumpZ(tester, ZButton('Done', onPressed: () => pressed++));
    Finder ring() => find.descendant(
      of: find.byType(AnimatedScale),
      matching: find.byWidgetPredicate(
        (widget) => widget is CustomPaint && widget.foregroundPainter != null,
      ),
    );
    expect(ring(), findsNothing);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(ring(), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);

    expect(pressed, 1);
  });

  testWidgets('the ring takes the colour for its ground', (tester) async {
    const own = Color(0xFF123456);
    for (final (ring, seen) in [(null, ZColors.dark.ink), (own, own)]) {
      await pumpZ(
        tester,
        ZTap(
          key: ValueKey(ring),
          label: 'Go on',
          onTap: () {},
          corner: 8,
          ring: ring,
          child: const Text('x'),
        ),
        dark: true,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();

      final rings = tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((paint) => paint.foregroundPainter)
          .whereType<ZFocusRing>();
      expect(rings.single.color, seen);
    }
  });

  Widget bar({bool restOver = false}) => ZRunningBar(
    workoutName: 'Push day',
    title: 'Overhead press',
    subtitle: 'Set 2 of 3',
    cover: const SizedBox.square(dimension: 48),
    tint: ZColors.light.peach,
    restOver: restOver,
    onTap: () {},
  );

  for (final (restOver, ring) in [
    (false, ZColors.light.ink),
    (true, ZColors.light.ink),
  ]) {
    testWidgets(
      'the ring stands out from the running bar, rest over: $restOver',
      (tester) async {
        FocusManager.instance.highlightStrategy =
            FocusHighlightStrategy.alwaysTraditional;
        addTearDown(
          () => FocusManager.instance.highlightStrategy =
              FocusHighlightStrategy.automatic,
        );
        await pumpZ(tester, bar(restOver: restOver));

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();

        expect(
          find.descendant(
            of: find.byType(ZRunningBar),
            matching: find.byType(CustomPaint),
          ),
          // Below the ring lie the shadow and the bar itself.
          paints
            ..rrect()
            ..rrect()
            ..rrect(color: ring, strokeWidth: 3),
        );
      },
    );
  }

  testWidgets('a screen reader finds what else it can do', (tester) async {
    final semantics = tester.ensureSemantics();
    var moved = 0;
    await pumpZ(
      tester,
      ZTap(
        label: 'Push day',
        onTap: () {},
        corner: 0,
        actions: {const CustomSemanticsAction(label: 'Move up'): () => moved++},
        child: const SizedBox.square(dimension: 60),
      ),
    );
    final node = tester.getSemantics(find.bySemanticsLabel('Push day'));
    node.owner!.performAction(
      node.id,
      SemanticsAction.customAction,
      node.getSemanticsData().customSemanticsActionIds!.single,
    );
    expect(moved, 1);
    semantics.dispose();
  });
}
