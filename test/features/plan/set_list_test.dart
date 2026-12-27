import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/set_kind.dart';
import 'package:zenith/features/plan/set_list.dart';
import 'package:zenith/ui/controls.dart';

import '../../helpers/redesign_checks.dart';

void main() {
  SetRow row(int number, {SetKind kind = SetKind.normal}) => (
    kind: kind,
    number: number,
    name: kind == SetKind.normal ? 'Set $number' : kind.label,
    amount: '60 kg × 8',
    fields: const Text('fields'),
    onKind: (_) {},
    onRemove: () {},
  );

  Future<List<int>> show(
    WidgetTester tester, {
    int? open,
    bool calm = false,
    double textScale = 1,
    Size size = referenceSize,
    VoidCallback? onAdd,
  }) async {
    final toggled = <int>[];
    await pumpZ(
      tester,
      SingleChildScrollView(
        child: SetList(
          [row(1, kind: SetKind.warmUp), row(1), row(2)],
          open: open,
          onToggle: toggled.add,
          onAdd: onAdd,
        ),
      ),
      calm: calm,
      textScale: textScale,
      size: size,
    );
    await tester.pumpAndSettle();
    return toggled;
  }

  testWidgets('a row says the set, a warm-up also its kind', (tester) async {
    var added = 0;
    final toggled = await show(tester, onAdd: () => added++);

    expect(find.text('60 kg × 8'), findsNWidgets(3));
    expect(find.text('Warm-up'), findsOneWidget);
    expect(find.text('fields'), findsNothing);
    expect(find.byType(ZSetKinds), findsNothing);
    await tester.tap(find.bySemanticsLabel('Set 2, 60 kg × 8'));
    await tester.tap(find.text('Add a set'));
    expect(toggled, [2]);
    expect(added, 1);
    await expectAccessibleTargets(tester);
  });

  testWidgets('the open row shows its fields and kinds', (tester) async {
    final semantics = tester.ensureSemantics();
    await show(tester, open: 1);

    expect(find.text('fields'), findsOneWidget);
    expect(find.byType(ZSetKinds), findsOneWidget);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Set 1, 60 kg × 8')),
      isSemantics(isButton: true, isExpanded: true),
    );
    semantics.dispose();
  });

  testWidgets('fits 200% text on a narrow phone, without motion', (
    tester,
  ) async {
    await show(
      tester,
      open: 0,
      calm: true,
      textScale: 2,
      size: const Size(320, 700),
    );

    expect(tester.takeException(), isNull);
  });
}
