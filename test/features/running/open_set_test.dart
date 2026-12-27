import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/set_kind.dart';
import 'package:zenith/features/running/open_set.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/controls.dart';
import 'package:zenith/ui/training/number_field.dart';

import 'running_harness.dart';

Finder _row(int number) => find.bySemanticsLabel(RegExp('^Set $number, \\d'));

Future<void> _open(WidgetTester tester, int number) async {
  await tester.ensureVisible(_row(number));
  await tester.pumpAndSettle();
  await tester.tap(_row(number));
  await tester.pumpAndSettle();
}

/// The fields of the open coming set, the second pair in the card.
Finder _field(String label) => find.descendant(
  of: find.byType(OpenSetFields),
  matching: find.byWidgetPredicate((w) => w is NumberField && w.label == label),
);

Future<void> _press(Running page, {int sets = 3}) async {
  for (var i = 3; i < sets; i++) {
    await page.stores.session.addSet(page.named('Overhead press').id);
  }
  await page.tester.pumpAndSettle();
}

void main() {
  testWidgets('a coming set opens in place, and only one at a time', (
    tester,
  ) async {
    final page = await Running.pump(tester);
    final semantics = tester.ensureSemantics();
    await _press(page, sets: 4);

    await _open(tester, 3);

    expect(find.byType(OpenSetFields), findsOneWidget);
    expect(find.byType(NumberField), findsNWidgets(4));
    expect(find.byType(ZSetKinds), findsOneWidget);
    // Another set does not become the one that is up.
    expect(find.text('Log set 2'), findsOneWidget);
    expect(tester.getSemantics(_row(3)), isSemantics(isExpanded: true));

    await _open(tester, 4);
    expect(find.byType(OpenSetFields), findsOneWidget);
    expect(tester.getSemantics(_row(3)), isSemantics(isExpanded: false));

    await page.tap('Set 2, change the kind of set');
    expect(find.byType(OpenSetFields), findsNothing);
    expect(find.byType(ZSetKinds), findsOneWidget);

    await page.tap('Set 2, change the kind of set');
    expect(find.byType(ZSetKinds), findsNothing);
    semantics.dispose();
  });

  testWidgets('a set is added below the last one and opens', (tester) async {
    final page = await Running.pump(tester);
    final semantics = tester.ensureSemantics();
    final before = page.named('Overhead press').sets.length;

    await page.tap('Add a set');
    await tester.pumpAndSettle();

    final sets = page.named('Overhead press').sets;
    expect(sets, hasLength(before + 1));
    expect(
      tester.widget<OpenSetFields>(find.byType(OpenSetFields)).set.id,
      sets.last.id,
    );
    expect(find.text('Log set 2'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('adding gives way when the sets need the room', (tester) async {
    final page = await Running.pump(tester);
    final semantics = tester.ensureSemantics();
    expect(find.bySemanticsLabel('Add a set'), findsOneWidget);

    await _press(page, sets: 14);
    expect(find.bySemanticsLabel('Add a set'), findsNothing);
    semantics.dispose();
  });

  testWidgets('its fields store what they turn to, also with a flick', (
    tester,
  ) async {
    final page = await Running.pump(tester);
    final semantics = tester.ensureSemantics();
    await _open(tester, 3);
    final up = page.stores.session.draftOf(
      page.named('Overhead press').sets[1],
    );

    await tester.fling(_field('Reps'), const Offset(0, -150), 1500);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 2));

    final changed = page.named('Overhead press').sets[2];
    final reps = tester.widget<NumberField>(_field('Reps')).value;
    expect(reps, greaterThan(8));
    expect(changed.planned.reps, reps);
    // Neither the exercise nor the set that is up moved.
    expect(page.openName, 'Overhead press');
    expect(
      page.stores.session.draftOf(page.named('Overhead press').sets[1]),
      up,
    );
    expect(find.text('Log set 2'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a drag beside its fields does not roll the exercises', (
    tester,
  ) async {
    final page = await Running.pump(tester);
    final semantics = tester.ensureSemantics();
    await _open(tester, 3);

    await tester.timedDragFrom(
      tester.getRect(_field('Weight')).bottomRight + const Offset(4, 0),
      const Offset(0, -250),
      const Duration(milliseconds: 500),
    );
    await tester.pumpAndSettle();

    expect(page.openName, 'Overhead press');
    semantics.dispose();
  });

  testWidgets('the picker changes the coming set, not the one that is up', (
    tester,
  ) async {
    final page = await Running.pump(tester);
    final semantics = tester.ensureSemantics();
    await _open(tester, 3);

    await tester.tapAt(
      tester.getRect(_field('Weight')).centerLeft + const Offset(30, 0),
    );
    await tester.pumpAndSettle();
    await page.tap('More weight');
    await page.tap('Done');

    final sets = page.named('Overhead press').sets;
    expect(sets[2].planned.kg, greaterThan(40));
    expect(sets[2].hasOwnWeight, isTrue);
    expect(page.stores.session.draftOf(sets[1]), isNull);
    expect(find.byType(OpenSetFields), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a kind is changed at once and the set keeps its place', (
    tester,
  ) async {
    final page = await Running.pump(tester);
    final semantics = tester.ensureSemantics();
    await _open(tester, 3);

    await page.tap('Warm-up, does not count');

    expect(
      [for (final set in page.named('Overhead press').sets) set.kind],
      [SetKind.normal, SetKind.normal, SetKind.warmUp],
    );
    expect(find.byType(OpenSetFields), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('the bin removes the set, and Undo brings it back closed', (
    tester,
  ) async {
    final page = await Running.pump(tester);
    final semantics = tester.ensureSemantics();
    await _open(tester, 3);

    await page.tap('Remove set 3');

    expect(page.named('Overhead press').sets, hasLength(2));
    expect(find.text('Set 3 removed'), findsOneWidget);
    await page.tap('Undo');
    expect(page.named('Overhead press').sets, hasLength(3));
    expect(find.byType(OpenSetFields), findsNothing);
    await page.expireNotes();
    semantics.dispose();
  });

  testWidgets('the only set has no bin', (tester) async {
    final page = await Running.pump(
      tester,
      prepare: (stores) async {
        final press = stores.session.current!.exercises[1];
        await stores.session.removeSet(press.id, setId: press.sets[2].id);
        await stores.session.removeSet(press.id, setId: press.sets[0].id);
      },
    );
    final semantics = tester.ensureSemantics();

    await page.tap('Set 1, change the kind of set');

    expect(find.byType(ZSetKinds), findsOneWidget);
    expect(find.bySemanticsLabel('Remove set 1'), findsNothing);
    semantics.dispose();
  });

  testWidgets('logged, the open set that is next is simply up', (tester) async {
    final page = await Running.pump(tester);
    final semantics = tester.ensureSemantics();
    await _open(tester, 3);

    await page.tap('Log set 2');
    page.stores.session.skipRest();
    await tester.pumpAndSettle();

    expect(find.byType(OpenSetFields), findsNothing);
    expect(find.byType(NumberField), findsNWidgets(2));
    expect(find.byType(ZSetKinds), findsNothing);
    semantics.dispose();
  });

  testWidgets('a later open set stays open over a log', (tester) async {
    final page = await Running.pump(tester);
    final semantics = tester.ensureSemantics();
    await _press(page, sets: 4);
    await _open(tester, 4);

    await page.tap('Log set 2');
    expect(find.byType(OpenSetFields), findsNothing);
    page.stores.session.skipRest();
    await tester.pumpAndSettle();

    expect(find.byType(OpenSetFields), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('the bin waits right after a log, as the buttons do', (
    tester,
  ) async {
    final page = await Running.pump(tester);
    final semantics = tester.ensureSemantics();
    await _press(page, sets: 4);
    await _open(tester, 4);

    await tester.tap(find.text('Log set 2'));
    page.stores.session.skipRest();
    await tester.pump();
    await tester.pump();
    tester.widget<ZSetKinds>(find.byType(ZSetKinds)).onRemove!();
    await tester.pumpAndSettle();

    expect(page.named('Overhead press').sets, hasLength(4));
    await tester.pump(ZMotion.tapGuard);
    semantics.dispose();
  });

  testWidgets('correcting a set closes the open one', (tester) async {
    final page = await Running.pump(tester);
    final semantics = tester.ensureSemantics();
    await _press(page, sets: 4);
    await _open(tester, 3);

    await page.tap('Edit set 1');

    expect(find.byType(OpenSetFields), findsNothing);
    expect(find.text('Save set 1'), findsOneWidget);
    await page.tap('Set 1, change the kind of set');
    expect(find.byType(ZSetKinds), findsOneWidget);

    // The next set leads back to logging, a later one also opens.
    await _open(tester, 4);
    expect(find.text('Log set 2'), findsOneWidget);
    expect(find.byType(OpenSetFields), findsOneWidget);
    await page.tap('Edit set 1');
    await _open(tester, 2);
    expect(find.text('Log set 2'), findsOneWidget);
    expect(find.byType(OpenSetFields), findsNothing);
    semantics.dispose();
  });

  testWidgets('a removed exercise forgets its open set', (tester) async {
    final page = await Running.pump(tester);
    final semantics = tester.ensureSemantics();
    await _open(tester, 3);

    final undo = await page.stores.session.removeExercise(
      page.named('Overhead press').id,
    );
    await tester.pumpAndSettle();
    await undo();
    await tester.pumpAndSettle();

    expect(find.byType(OpenSetFields), findsNothing);
    semantics.dispose();
  });

  for (final (size, calm) in [
    (const Size(320, 640), false),
    (const Size(360, 700), true),
  ]) {
    testWidgets('ten sets, large text, ${size.width} wide', (tester) async {
      final page = await Running.pump(
        tester,
        size: size,
        textScale: 2,
        calm: calm,
      );
      final semantics = tester.ensureSemantics();
      await _press(page, sets: 10);

      final more = find.bySemanticsLabel(RegExp('^and \\d+ more'));
      await tester.ensureVisible(more);
      await tester.pumpAndSettle();
      await tester.tap(more);
      await tester.pumpAndSettle();
      await _open(tester, 10);

      expect(tester.takeException(), isNull);
      expect(find.byType(OpenSetFields), findsOneWidget);
      expect(find.text('Wind-down').hitTestable(), findsOneWidget);
      semantics.dispose();
    });
  }
}
