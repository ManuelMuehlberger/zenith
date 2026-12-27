import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/set_kind.dart';
import 'package:zenith/features/plan/set_list.dart';
import 'package:zenith/ui/training.dart';

import '../../helpers/redesign_checks.dart';
import 'plan_harness.dart';

const _second = 'Set 2, 62.5 kg × 8';

List<SetEntry> _sets(SampleStores stores) =>
    pushDayOf(stores).exercises.first.sets;

Future<SampleStores> _open(
  WidgetTester tester, {
  Size size = referenceSize,
  double textScale = 1,
}) async {
  final stores = await pumpPlan(tester, size: size, textScale: textScale);
  // With large text the page has not built the row yet.
  if (textScale > 1) {
    await tester.scrollUntilVisible(
      find.bySemanticsLabel('Bench press, 4 × 8, 62.5 kg'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
  }
  await tester.ensureVisible(
    find.bySemanticsLabel('Bench press, 4 × 8, 62.5 kg'),
  );
  await tester.pumpAndSettle();
  await openBench(tester);
  await tester.ensureVisible(find.bySemanticsLabel('Each set'));
  await tester.pumpAndSettle();
  await tap(tester, 'Each set');
  return stores;
}

Finder _field(String label) =>
    find.byWidgetPredicate((w) => w is NumberField && w.label == label);

/// A tap on the number of the field [label].
Future<void> _tapField(WidgetTester tester, String label) async {
  final field = tester.getRect(_field(label));
  await tester.tapAt(field.centerLeft + const Offset(30, 0));
  await tester.pumpAndSettle();
}

/// Opens a row that may lie below what is seen.
Future<void> _openRow(WidgetTester tester, String label) async {
  await tester.ensureVisible(find.bySemanticsLabel(label));
  await tester.pumpAndSettle();
  await tap(tester, label);
}

Finder get _bins => find.bySemanticsLabel(RegExp('^Remove set'));

void main() {
  testWidgets('one set is open at a time', (tester) async {
    await _open(tester);
    expect(_field('Weight'), findsNothing);

    await tap(tester, _second);
    expect(_bins, findsOneWidget);
    await tap(tester, 'Set 3, 62.5 kg × 8');
    expect(find.bySemanticsLabel('Remove set 3'), findsOneWidget);
    expect(_field('Weight'), findsOneWidget);
    await tap(tester, 'Set 3, 62.5 kg × 8');
    expect(_bins, findsNothing);
  });

  for (final (way, up) in const [(96.0, false), (-96.0, true)]) {
    testWidgets('a drag ${up ? 'up' : 'down'} on a field turns it, the sheet '
        'neither scrolls nor closes', (tester) async {
      final stores = await _open(tester, size: const Size(390, 640));
      await _openRow(tester, _second);
      final field = _field('Weight');
      final before = tester.getTopLeft(field);

      await tester.timedDrag(
        field,
        Offset(0, way),
        const Duration(milliseconds: 600),
      );
      await tester.pumpAndSettle();
      await stored(tester);

      expect(tester.getTopLeft(field), before);
      expect(_sets(stores)[1].kg, up ? greaterThan(62.5) : lessThan(62.5));
    });
  }

  testWidgets('the arrows open the standing wheel over the sheet', (
    tester,
  ) async {
    final stores = await _open(tester);
    await tap(tester, _second);
    final field = tester.getRect(_field('Reps'));

    await tester.tapAt(field.centerRight - const Offset(24, 0));
    await tester.pumpAndSettle();
    // The value below the middle.
    await tester.tapAt(field.center + const Offset(0, 52));
    await tester.pumpAndSettle();
    await closeSheet(tester);
    await stored(tester);

    expect(_sets(stores)[1].reps, 9);
    // The wheel closed, the sheet stayed.
    expect(find.byType(SetList), findsOneWidget);
  });

  testWidgets('the weight picker stands in place of the sheet and comes back '
      'to the same set', (tester) async {
    final stores = await _open(tester);
    await tap(tester, _second);

    await _tapField(tester, 'Weight');
    expect(find.byType(SetList), findsNothing);
    expect(find.text('Set 2'), findsOneWidget);
    await tap(tester, 'More weight');
    expect(find.bySemanticsLabel('65 kg'), findsOneWidget);
    await tap(tester, 'Done');

    expect(_sets(stores).map((set) => set.kg), [62.5, 65, 62.5, 62.5]);
    expect(find.bySemanticsLabel('Remove set 2'), findsOneWidget);
    await _tapField(tester, 'Weight');
    await closeSheet(tester);
    expect(find.bySemanticsLabel('Remove set 2'), findsOneWidget);
    await _tapField(tester, 'Weight');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Remove set 2'), findsOneWidget);
    await _tapField(tester, 'Weight');
    await tester.drag(find.text('Set 2'), const Offset(0, 600));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Remove set 2'), findsOneWidget);
  });

  testWidgets('a number of reps is picked with one tap', (tester) async {
    final stores = await _open(tester);
    await tap(tester, _second);

    await _tapField(tester, 'Reps');
    await tap(tester, '12 reps');

    expect(_sets(stores).map((set) => set.reps), [8, 12, 8, 8]);
    expect(find.bySemanticsLabel('Set 2, 62.5 kg × 12'), findsOneWidget);
    expect(find.bySemanticsLabel('Remove set 2'), findsOneWidget);
  });

  testWidgets('two taps of a field open one picker and keep the page', (
    tester,
  ) async {
    await _open(tester);
    await tap(tester, _second);
    final at =
        tester.getRect(_field('Weight')).centerLeft + const Offset(30, 0);

    await tester.tapAt(at);
    await tester.tapAt(at);
    await tester.pumpAndSettle();
    await tap(tester, 'Done');
    await closeSheet(tester);

    expect(find.bySemanticsLabel('Cover, folder and more'), findsOneWidget);
    expect(find.byType(SetList), findsNothing);
  });

  testWidgets('"Undo" over the open sheet brings back the sets as before', (
    tester,
  ) async {
    final stores = await _open(tester);
    await tap(tester, _second);
    await tap(tester, 'Warm-up, does not count');
    final before = [for (final set in _sets(stores)) (set.kind, set.kg)];

    await tap(tester, 'Remove warm-up');
    expect(find.text('Warm-up removed'), findsOneWidget);
    expect(_sets(stores), hasLength(3));
    expect(_bins, findsNothing);
    // Another one is open by now, and stays the open one.
    await tap(tester, 'Set 2, 62.5 kg × 8');
    await tap(tester, 'Undo');

    expect([for (final set in _sets(stores)) (set.kind, set.kg)], before);
    expect(find.bySemanticsLabel('Remove set 2'), findsOneWidget);
    expect(find.byType(SetList), findsOneWidget);
    await endNotes(tester);
  });

  testWidgets('the only set has no bin', (tester) async {
    final stores = await _open(tester);
    for (final set in [4, 3, 2]) {
      await tap(tester, 'Set $set, 62.5 kg × 8');
      await tap(tester, 'Remove set $set');
    }
    await tap(tester, 'Set 1, 62.5 kg × 8');

    expect(_sets(stores), hasLength(1));
    expect(_bins, findsNothing);
    await endNotes(tester);
  });

  testWidgets('an added set opens, after the last normal one', (tester) async {
    final stores = await _open(tester);
    await tap(tester, 'Set 4, 62.5 kg × 8');
    await tap(tester, 'Wind-down, counts as volume only');

    await tap(tester, 'Add a set');

    expect(_sets(stores).map((set) => set.kind), [
      for (var i = 0; i < 4; i++) SetKind.normal,
      SetKind.windDown,
    ]);
    expect(find.bySemanticsLabel('Remove set 4'), findsOneWidget);
    expect(find.bySemanticsLabel('Remove set 4').hitTestable(), findsOneWidget);
  });

  testWidgets('fits 200% text on a narrow phone', (tester) async {
    await _open(tester, size: const Size(320, 640), textScale: 2);
    await _openRow(tester, _second);

    expect(tester.takeException(), isNull);
    await tester.ensureVisible(_field('Weight'));
    await _tapField(tester, 'Weight');
    expect(tester.takeException(), isNull);
    await tap(tester, 'Done');
    await tester.ensureVisible(_field('Reps'));
    await _tapField(tester, 'Reps');
    expect(tester.takeException(), isNull);
  });
}
