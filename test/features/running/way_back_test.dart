import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/features/running/card_shell.dart';
import 'package:zenith/features/running/way_back.dart';
import 'package:zenith/ui/icons.dart';

import 'running_harness.dart';

Future<void> _addRowing(SampleStores stores) =>
    stores.session.addExercise(catalogue(stores, 'Rowing machine'));

Finder _button() => find.byType(WayBack);

ZIcon _arrow(WidgetTester tester) => tester
    .widget<ZGlyph>(
      find.descendant(of: _button(), matching: find.byType(ZGlyph)),
    )
    .icon;

/// Puts [name] into the window.
Future<void> _look(Running page, String name) async {
  await page.stores.session.selectExercise(page.named(name).id);
  await page.tester.pumpAndSettle();
}

void main() {
  testWidgets('takes the place of the name and leads back', (tester) async {
    final page = await Running.pump(tester);
    expect(_button(), findsNothing);
    expect(find.text('Push day'), findsOneWidget);

    await _look(page, 'Incline dumbbell');

    expect(find.text('Push day'), findsNothing);
    expect(_arrow(tester), ZIcon.arrowUp);
    expect(tester.getSize(_button()).height, 48);
    await page.tap('Back to Overhead press, set 2 of 3');
    expect(page.openName, 'Overhead press');
    expect(_button(), findsNothing);
    expect(find.text('Push day'), findsOneWidget);

    await _look(page, 'Bench press');
    expect(_arrow(tester), ZIcon.arrowDown);
  });

  testWidgets('counts the break, on the rust that shrinks', (tester) async {
    final page = await Running.pump(tester, resting: true);
    await _look(page, 'Incline dumbbell');

    final rust = find.descendant(
      of: _button(),
      matching: find.byType(RestFill),
    );
    Text text() => tester.widget(
      find.descendant(of: _button(), matching: find.textContaining('then')),
    );
    expect(text().data, '1:12, then set 2');
    expect(rust, findsOneWidget);

    await page.pass(const Duration(seconds: 2));
    expect(text().data, '1:10, then set 2');

    await page.pass(const Duration(seconds: 71));
    expect(rust, findsNothing);
    expect(
      find.bySemanticsLabel('Back to Overhead press, set 2 of 3'),
      findsOneWidget,
    );
  });

  testWidgets('a logged set makes its exercise the next one', (tester) async {
    final page = await Running.pump(tester);
    await _look(page, 'Incline dumbbell');

    await page.tap('Log set 1');

    expect(page.openName, 'Incline dumbbell');
    expect(_button(), findsNothing);
  });

  testWidgets('leads to a running cardio clock', (tester) async {
    final page = await Running.pump(tester, prepare: _addRowing);
    await page.stores.session.startCardio(page.named('Rowing machine').id);
    await _look(page, 'Incline dumbbell');

    expect(_arrow(tester), ZIcon.arrowDown);
    await page.tap('Back to Rowing machine, 10 min');
    expect(page.openName, 'Rowing machine');
    page.stores.session.pauseCardio();
    await tester.pumpAndSettle();
  });

  testWidgets('is not there before the first set', (tester) async {
    final page = await Running.pump(
      tester,
      prepare: (stores) async {
        await stores.session.discard();
        await stores.session.start(stores.plans.plans.first);
      },
    );
    await _look(page, page.workout.exercises[1].exercise.name);

    expect(_button(), findsNothing);
  });

  testWidgets('fits large text on a small phone', (tester) async {
    for (final width in [360.0, 320.0]) {
      final page = await Running.pump(
        tester,
        size: Size(width, 780),
        textScale: 2,
        resting: true,
        calm: true,
      );
      await _look(page, 'Incline dumbbell');

      expect(tester.getSize(_button()).height, 48);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    }
  });
}
