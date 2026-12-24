import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/ui/training/dumbbell_picker.dart';

import '../../helpers/redesign_checks.dart';

class _Parent extends StatefulWidget {
  const _Parent(this.kg);
  final double kg;

  @override
  State<_Parent> createState() => _ParentState();
}

class _ParentState extends State<_Parent> {
  late double kg = widget.kg;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(20),
    child: DumbbellPicker(
      kg: kg,
      unit: WeightUnit.kg,
      onChanged: (next) => setState(() => kg = next),
    ),
  );
}

double _kg(WidgetTester tester) =>
    tester.state<_ParentState>(find.byType(_Parent)).kg;

void main() {
  testWidgets('a size beside the weight picks it, and moves to the middle', (
    tester,
  ) async {
    await pumpZ(tester, const _Parent(22));

    await tester.tap(find.text('24'));
    await tester.pumpAndSettle();

    expect(_kg(tester), 24);
    expect(
      tester.getCenter(find.text('24')).dx,
      closeTo(tester.getCenter(find.byType(DumbbellPicker)).dx, 6),
    );
    expect(find.text('For one dumbbell'), findsOneWidget);
  });

  testWidgets('a weight between two sizes stands among them', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpZ(tester, const _Parent(22.5));

    for (final label in ['22 kg', '22.5 kg', '24 kg']) {
      expect(find.bySemanticsLabel(label), findsOneWidget);
    }
    await tester.tap(find.bySemanticsLabel('22 kg'));
    await tester.pumpAndSettle();
    expect(_kg(tester), 22);
    expect(find.bySemanticsLabel('22.5 kg'), findsNothing);
    semantics.dispose();
  });

  testWidgets('starts at 0 and counts in ones up to 10', (tester) async {
    await pumpZ(tester, const _Parent(0));

    await tester.tap(find.text('1'));
    await tester.pumpAndSettle();

    expect(_kg(tester), 1);
  });

  testWidgets('fits 320 with large text', (tester) async {
    await pumpZ(
      tester,
      const _Parent(60),
      size: const Size(320, 700),
      textScale: 2,
      calm: true,
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('its sizes are large enough to tap', (tester) async {
    await pumpZ(tester, const _Parent(22));

    await expectAccessibleTargets(tester);
  });
}
