import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/set_kind.dart';
import 'package:zenith/ui/controls.dart';

import '../../helpers/redesign_checks.dart';

const _label = 'Warm-up, change the kind of set';

void main() {
  late List<SetKind> chosen;
  late int removed;

  setUp(() {
    chosen = [];
    removed = 0;
  });

  Widget button({SetKind kind = SetKind.warmUp, bool removes = false}) =>
      ZSetKindButton(
        kind: kind,
        number: 2,
        name: kind.label,
        onChanged: chosen.add,
        onRemove: removes ? () => removed++ : null,
      );

  Future<void> open(WidgetTester tester) async {
    await tester.tap(find.byType(ZSetKindButton));
    await tester.pumpAndSettle();
  }

  testWidgets('says which set it changes and is large enough', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpZ(tester, button());

    expect(find.bySemanticsLabel(_label), findsOneWidget);
    expect(tester.getSize(find.byType(ZSetKindButton)), const Size(44, 44));
    await expectAccessibleTargets(tester);
    semantics.dispose();
  });

  testWidgets('a normal set shows its number, the others a curve', (
    tester,
  ) async {
    await pumpZ(tester, button(kind: SetKind.normal));
    expect(find.text('2'), findsOneWidget);

    await pumpZ(tester, button());
    expect(find.text('2'), findsNothing);
  });

  testWidgets('the menu names the three kinds and marks the current one', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pumpZ(tester, button());
    await open(tester);

    for (final text in [
      'Warm-up',
      'Does not count',
      'Set',
      'Counts for everything',
      'Wind-down',
      'Counts as volume only',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.text('Remove set'), findsNothing);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Warm-up, Does not count')),
      isSemantics(isSelected: true, isButton: true),
    );
    semantics.dispose();
  });

  testWidgets('choosing a kind tells it once and closes the menu', (
    tester,
  ) async {
    await pumpZ(tester, button());
    await open(tester);

    await tester.tap(find.text('Wind-down'));
    await tester.pumpAndSettle();

    expect(chosen, [SetKind.windDown]);
    expect(find.text('Does not count'), findsNothing);
  });

  testWidgets('the current kind, a tap outside and back change nothing', (
    tester,
  ) async {
    await pumpZ(tester, button());

    await open(tester);
    await tester.tap(find.text('Warm-up'));
    await tester.pumpAndSettle();
    await open(tester);
    await tester.tapAt(const Offset(4, 800));
    await tester.pumpAndSettle();
    await open(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('Does not count'), findsNothing);
    expect(chosen, isEmpty);
  });

  testWidgets('a set can be removed where that is offered', (tester) async {
    await pumpZ(tester, button(removes: true));
    await open(tester);

    await tester.tap(find.text('Remove set'));
    await tester.pumpAndSettle();

    expect(removed, 1);
    expect(chosen, isEmpty);
  });

  testWidgets('the menu stays on screen with large text and without motion', (
    tester,
  ) async {
    await pumpZ(
      tester,
      Align(alignment: Alignment.bottomRight, child: button(removes: true)),
      size: const Size(320, 640),
      textScale: 2,
      calm: true,
    );

    await tester.tap(find.byType(ZSetKindButton));
    await tester.pump();
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(tester.hasRunningAnimations, isFalse);
    final item = tester.getRect(find.text('Does not count'));
    expect(item.left, greaterThanOrEqualTo(0));
    expect(item.right, lessThanOrEqualTo(320));
  });
}
