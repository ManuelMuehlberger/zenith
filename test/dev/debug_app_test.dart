import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/zenith_app.dart';
import 'package:zenith/dev/debug_app.dart';
import 'package:zenith/dev/sample_stores.dart';

import '../helpers/redesign_checks.dart';

/// The time stands still, so a rest that counts down cannot keep a page busy.
DateTime _now() => DateTime(2026, 12, 22, 18);

Future<void> _holdTwoFingers(WidgetTester tester) async {
  final first = await tester.startGesture(const Offset(100, 300));
  final second = await tester.startGesture(const Offset(250, 300));
  await tester.pump(DebugApp.hold);
  await first.up();
  await second.up();
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('two fingers open the page that switches the data', (
    tester,
  ) async {
    await tester.runAsync(loadZenithFonts);
    await tester.pumpWidget(DebugApp(now: _now));

    await _holdTwoFingers(tester);
    expect(find.text('Debug'), findsOneWidget);

    await tester.tap(find.text('running'));
    await tester.pumpAndSettle();
    expect(find.text('Debug'), findsNothing);
    expect(find.text('Set 2 of 3'), findsOneWidget);
    final app = tester.widget<ZenithApp>(find.byType(ZenithApp));
    expect((app.stores as SampleStores).data.now(), _now());
  });

  testWidgets('every page button opens its page', (tester) async {
    await tester.runAsync(loadZenithFonts);
    await tester.pumpWidget(DebugApp(now: _now));
    await _holdTwoFingers(tester);
    final names = [
      'Gallery',
      'Running workout',
      'Finish',
      'Workout page',
      'Exercise picker',
      'Exercise library',
      'Exercise info',
      'Own exercise',
      'Strength',
      'Exercise progress',
      'Volume',
      'Body weight',
      'History',
      'Workout time',
      'Past workout',
      'Profile',
      'First start',
      'Achievements',
    ];

    for (final name in names) {
      await tester.scrollUntilVisible(
        find.text(name),
        100,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text(name));
      await tester.pumpAndSettle();
      expect(find.text('Debug'), findsNothing, reason: name);
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      navigator.pop();
      await tester.pumpAndSettle();
      expect(find.text('Debug'), findsOneWidget, reason: name);
    }
  });

  testWidgets('waits for a window with a size', (tester) async {
    addTearDown(tester.view.reset);
    tester.view.physicalSize = Size.zero;
    await tester.pumpWidget(DebugApp(now: _now));
    expect(find.byType(ZenithApp), findsNothing);

    tester.view.reset();
    await tester.pump();

    expect(find.byType(ZenithApp), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
