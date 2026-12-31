import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/dumbbells.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/ui/controls.dart';
import 'package:zenith/ui/training.dart';
import 'package:zenith/ui/training/dumbbell_sizes.dart';

import '../../helpers/redesign_checks.dart';

class _Parent extends StatefulWidget {
  const _Parent({this.unit = WeightUnit.kg});
  final WeightUnit unit;

  @override
  State<_Parent> createState() => _ParentState();
}

class _ParentState extends State<_Parent> {
  late var gym = Dumbbells.usual(widget.unit);

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.all(20),
    child: DumbbellSizes(
      dumbbells: gym,
      unit: widget.unit,
      onChanged: (next) => setState(() => gym = next),
    ),
  );
}

List<double> _stored(WidgetTester tester) =>
    tester.state<_ParentState>(find.byType(_Parent)).gym.stored;

Future<void> _tap(WidgetTester tester, String label) async {
  await tester.tap(find.bySemanticsLabel(label));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('steps and the heaviest one', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpZ(tester, const _Parent());

    await _tap(tester, 'Every 2.5');
    expect(find.byType(HeaviestDumbbellStepper), findsOneWidget);
    await _tap(tester, 'Higher heaviest dumbbell');

    expect(_stored(tester), [1, 2.5, 60]);
    for (var i = 0; i < 4; i++) {
      await _tap(tester, 'Lower heaviest dumbbell');
    }
    expect(_stored(tester), [1, 2.5, 20]);
    final heaviest = tester.widget<ZStepper>(find.byType(ZStepper).first);
    expect(heaviest.onLess, isNull);
    semantics.dispose();
  });

  testWidgets('an odd size is added once and removed again', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpZ(tester, const _Parent());
    expect(find.text('None'), findsOneWidget);

    await _tap(tester, 'Add');
    expect(_stored(tester).skip(3), [28.5]);
    expect(find.text('Added'), findsOneWidget);
    await _tap(tester, 'Lower other size');
    expect(find.text('28 kg'), findsOneWidget);
    // 28 is there anyway.
    expect(find.text('Added'), findsOneWidget);
    await _tap(tester, 'Remove 28.5 kg');
    expect(_stored(tester), hasLength(3));
    semantics.dispose();
  });

  testWidgets('pounds have their own steps', (tester) async {
    await pumpZ(tester, const _Parent(unit: WeightUnit.lb));

    expect(find.text('Up to 25 lb'), findsOneWidget);
    expect(find.text('Every 10'), findsOneWidget);
    expect(find.text('100 lb'), findsOneWidget);
  });

  testWidgets('fits 320 with text twice as large', (tester) async {
    await pumpZ(
      tester,
      const _Parent(),
      size: const Size(320, 640),
      textScale: 2,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('everything is large enough to tap', (tester) async {
    await pumpZ(tester, const _Parent());

    await expectAccessibleTargets(tester);
  });

  testWidgets('the sheet shows a change at once and passes it on', (
    tester,
  ) async {
    final changes = <Dumbbells>[];
    var closed = 0;
    await pumpZ(
      tester,
      Builder(
        builder: (context) => ZButton(
          'Open',
          onPressed: () => unawaited(
            showDumbbellSizesSheet(
              context,
              dumbbells: Dumbbells.usual(WeightUnit.kg),
              unit: WeightUnit.kg,
              onChanged: changes.add,
            ).then((_) => closed++),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Every 2').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();

    expect(changes.last.stored, [2, 2, 50, 28.5]);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.byType(DumbbellSizes), findsNothing);
    // Whoever opened it is told.
    expect(closed, 1);
  });

  testWidgets('each setting is a line under a divider', (tester) async {
    await pumpZ(
      tester,
      DumbbellSizes(
        dumbbells: Dumbbells.usual(WeightUnit.kg),
        unit: WeightUnit.kg,
        onChanged: (_) {},
      ),
    );

    final lines = tester.widgetList<ZSettingLine>(find.byType(ZSettingLine));
    expect(lines.map((line) => line.title), [
      'Up to 10 kg',
      'Above 10 kg',
      'Heaviest',
      'Other sizes',
    ]);
    expect(lines.every((line) => line.line), isTrue);
  });
}
