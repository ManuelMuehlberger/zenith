import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/close_layer.dart';

import '../helpers/redesign_checks.dart';

/// A button below the layer, and one above it.
Future<List<String>> _pump(WidgetTester tester) async {
  final done = <String>[];
  Widget button(String name) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: () => done.add(name),
    child: SizedBox(width: 100, height: 100, child: Text(name)),
  );
  await pumpZ(
    tester,
    SizedBox(
      width: 300,
      height: 400,
      child: Stack(
        children: [
          button('Below'),
          Positioned.fill(
            child: CloseLayer(
              onClose: () => done.add('close'),
              child: Positioned(left: 0, bottom: 0, child: button('Above')),
            ),
          ),
        ],
      ),
    ),
  );
  await tester.pump();
  return done;
}

void main() {
  testWidgets('a tap beside only closes, a tap on the child is its own', (
    tester,
  ) async {
    final done = await _pump(tester);

    await tester.tap(find.text('Below'), warnIfMissed: false);
    await tester.tap(find.text('Above'));

    expect(done, ['close', 'Above']);
  });

  testWidgets('a drag beside and Escape close it', (tester) async {
    final done = await _pump(tester);

    await tester.drag(
      find.text('Below'),
      const Offset(0, 60),
      warnIfMissed: false,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);

    expect(done, ['close', 'close']);
  });

  testWidgets('it takes a drag before a pull of the whole page', (
    tester,
  ) async {
    final done = <String>[];
    await pumpZ(
      tester,
      GestureDetector(
        onVerticalDragStart: (_) => done.add('page'),
        child: SizedBox(
          width: 300,
          height: 400,
          child: CloseLayer(
            onClose: () => done.add('close'),
            child: const Positioned(left: 0, bottom: 0, child: Text('Above')),
          ),
        ),
      ),
    );

    for (final way in const [Offset(0, 90), Offset(0, -50), Offset(60, 5)]) {
      await tester.timedDrag(
        find.byType(CloseLayer),
        way,
        const Duration(milliseconds: 400),
      );
    }

    expect(done, ['close', 'close', 'close']);
  });

  testWidgets('screen readers get a button, and nothing below', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester);

    expect(find.semantics.byLabel('Close'), findsOne);
    expect(find.semantics.byLabel('Above'), findsOne);
    expect(find.semantics.byLabel('Below'), findsNothing);
    semantics.dispose();
  });

  testWidgets('a portal opens over the whole page, and hides it', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    var open = true;
    await pumpZ(
      tester,
      CloseLayerHost(
        child: Column(
          children: [
            const Text('Page'),
            StatefulBuilder(
              builder: (context, setState) => CloseLayerPortal(
                open: open,
                onClose: () => setState(() => open = false),
                builder: (context) =>
                    const Positioned(left: 0, bottom: 0, child: Text('Sheet')),
                child: const Text('Field'),
              ),
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.semantics.byLabel('Sheet'), findsOne);
    expect(find.semantics.byLabel('Close'), findsOne);
    expect(find.semantics.byLabel('Page'), findsNothing);

    await tester.tap(find.text('Page'), warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(find.text('Sheet'), findsNothing);
    expect(find.semantics.byLabel('Page'), findsOne);
    semantics.dispose();
  });

  testWidgets('what leaves can no longer be used or read', (tester) async {
    final semantics = tester.ensureSemantics();
    final done = <String>[];
    var open = true;
    late StateSetter change;
    final lit = GlobalKey();
    await pumpZ(
      tester,
      CloseLayerHost(
        child: Column(
          children: [
            GestureDetector(
              onTap: () => done.add('page'),
              child: Text('Page', key: lit),
            ),
            StatefulBuilder(
              builder: (context, setState) {
                change = setState;
                return CloseLayerPortal(
                  open: open,
                  onClose: () => done.add('close'),
                  dim: CloseLayerDim(
                    lit: lit,
                    corners: BorderRadius.zero,
                    moves: const AlwaysStoppedAnimation(0),
                  ),
                  builder: (context) => Positioned(
                    left: 0,
                    bottom: 0,
                    child: GestureDetector(
                      onTap: () => done.add('sheet'),
                      child: const Text('Sheet'),
                    ),
                  ),
                  child: const SizedBox.shrink(),
                );
              },
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    change(() => open = false);
    await tester.pump();
    await tester.pump();
    expect(find.text('Sheet'), findsOne);
    expect(find.semantics.byLabel('Sheet'), findsNothing);
    expect(find.semantics.byLabel('Page'), findsOne);
    await tester.tap(find.text('Sheet'), warnIfMissed: false);
    await tester.tap(find.text('Page'));
    expect(done, ['page']);

    await tester.pumpAndSettle();
    expect(find.text('Sheet'), findsNothing);
    semantics.dispose();
  });

  testWidgets('the darkening leaves the lit part free', (tester) async {
    final lit = GlobalKey();
    await pumpZ(
      tester,
      Align(
        alignment: Alignment.topLeft,
        child: SizedBox(key: lit, width: 60, height: 40),
      ),
    );
    final painter = BackdropPainter(
      color: const Color(0x80000000),
      dim: CloseLayerDim(
        lit: lit,
        corners: BorderRadius.zero,
        moves: const AlwaysStoppedAnimation(0),
      ),
      shown: const AlwaysStoppedAnimation(1),
      context: tester.element(find.byType(Align).last),
    );

    expect(
      (Canvas canvas) => painter.paint(canvas, const Size(300, 200)),
      paints..path(
        includes: const [Offset(70, 20), Offset(30, 50), Offset(290, 190)],
        excludes: const [Offset(30, 20), Offset(1, 1), Offset(59, 39)],
      ),
    );
  });

  group('what waits for the sheet', () {
    /// Starts to wait below a layer that is as far as [layer] says.
    Future<List<int>> wait(
      WidgetTester tester,
      ArrivalWait arrival,
      Animation<double>? layer,
    ) async {
      final done = <int>[];
      late BuildContext below;
      final child = Builder(
        builder: (context) {
          below = context;
          return const SizedBox();
        },
      );
      await pumpZ(
        tester,
        layer == null ? child : CloseLayerShown(animation: layer, child: child),
      );
      arrival.start(below, () => done.add(1));
      return done;
    }

    testWidgets('starts at once without one', (tester) async {
      expect(await wait(tester, ArrivalWait(), null), [1]);
    });

    testWidgets('starts once when it is up', (tester) async {
      final way = AnimationController(vsync: tester, duration: ZMotion.sheet);
      addTearDown(way.dispose);
      final done = await wait(tester, ArrivalWait(), way);
      way.value = .9;
      expect(done, isEmpty);

      way.value = 1;
      way.value = 0;
      way.value = 1;
      expect(done, [1]);
    });

    testWidgets('does not start after it was stopped', (tester) async {
      final way = AnimationController(vsync: tester, duration: ZMotion.sheet);
      addTearDown(way.dispose);
      final arrival = ArrivalWait();
      final done = await wait(tester, arrival, way);

      arrival.stop();
      way.value = 1;
      expect(done, isEmpty);
    });
  });
}
