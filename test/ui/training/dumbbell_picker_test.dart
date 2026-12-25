import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/dumbbells.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/ui/training/dumbbell_picker.dart';
import 'package:zenith/ui/training/dumbbell_scene.dart';

import '../../helpers/redesign_checks.dart';

class _Parent extends StatefulWidget {
  const _Parent(this.kg, {this.onSizes});
  final double kg;
  final VoidCallback? onSizes;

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
      dumbbells: Dumbbells.usual(WeightUnit.kg).withOwn(28.5),
      onSizes: widget.onSizes,
      onChanged: (next) => setState(() => kg = next),
    ),
  );
}

double _kg(WidgetTester tester) =>
    tester.state<_ParentState>(find.byType(_Parent)).kg;

DumbbellScene _scene(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((paint) => paint.painter)
    .whereType<DumbbellScene>()
    .single;

SemanticsNode _node(WidgetTester tester) =>
    tester.getSemantics(find.bySemanticsLabel('Dumbbell'));

/// Taps the ruler [places] beside the dumbbell.
Future<void> _tap(WidgetTester tester, int places) async {
  final middle = tester.getCenter(find.byType(DumbbellPicker));
  await tester.tapAt(middle + Offset(places * DumbbellScene.pitch, 0));
  await tester.pumpAndSettle();
}

Future<void> _drag(WidgetTester tester, double places) async {
  await tester.timedDrag(
    find.byType(DumbbellPicker),
    Offset(places * DumbbellScene.pitch, 0),
    const Duration(seconds: 2),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a tap on a size rolls the dumbbell there', (tester) async {
    await pumpZ(tester, const _Parent(22));

    await _tap(tester, 1);
    expect(_kg(tester), 24);
    expect(_scene(tester).marks[_scene(tester).at().round()].shown, 24);
    await _tap(tester, -2);
    expect(_kg(tester), 20);
    expect(find.text('For one dumbbell'), findsOneWidget);
  });

  testWidgets('it rolls against the finger and stops at odd sizes', (
    tester,
  ) async {
    await pumpZ(tester, const _Parent(28));

    await _drag(tester, -1.2);
    expect(_kg(tester), 28.5);
    await _drag(tester, -1.2);
    expect(_kg(tester), 30);
    await _drag(tester, 2.2);
    expect(_kg(tester), 28);
  });

  testWidgets('a flick goes on', (tester) async {
    await pumpZ(tester, const _Parent(12));

    await tester.fling(
      find.byType(DumbbellPicker),
      const Offset(-120, 0),
      1500,
    );
    await tester.pumpAndSettle();

    expect(_kg(tester), greaterThan(16));
  });

  testWidgets('stops at both ends', (tester) async {
    await pumpZ(tester, const _Parent(2));
    await _drag(tester, 4);
    expect(_kg(tester), 1);

    await pumpZ(tester, const SizedBox());
    await pumpZ(tester, const _Parent(48));
    await _drag(tester, -4);
    expect(_kg(tester), 50);
  });

  testWidgets('a weight between two sizes stands among them', (tester) async {
    await pumpZ(tester, const _Parent(22.5));
    List<double> near() => [
      for (final mark in _scene(tester).marks)
        if ((mark.shown - 23).abs() < 1.5) mark.shown,
    ];

    expect(near(), [22, 22.5, 24]);
    await _tap(tester, -1);
    expect(_kg(tester), 22);
    expect(near(), [22, 24]);
    expect(_scene(tester).at(), _scene(tester).at().roundToDouble());
  });

  testWidgets('only sizes that were added are marked', (tester) async {
    await pumpZ(tester, const _Parent(22.5));

    expect(
      [
        for (final mark in _scene(tester).marks)
          if (mark.own) mark.shown,
      ],
      [28.5],
    );
  });

  testWidgets('a screen reader moves it a size', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpZ(tester, const _Parent(28));
    final node = _node(tester);

    expect(node.value, '28 kg');
    expect((node.decreasedValue, node.increasedValue), ('26 kg', '28.5 kg'));
    node.owner!.performAction(node.id, SemanticsAction.increase);
    await tester.pumpAndSettle();
    expect(_kg(tester), 28.5);
    semantics.dispose();
  });

  testWidgets('opens the sizes of the gym', (tester) async {
    var opened = 0;
    await pumpZ(tester, _Parent(22, onSizes: () => opened++));

    await tester.tap(find.text('Your dumbbells'));
    expect(opened, 1);
    await expectAccessibleTargets(tester);
    await pumpZ(tester, const _Parent(22));
    expect(find.text('Your dumbbells'), findsNothing);
  });

  testWidgets('does not roll when the phone asks for less motion', (
    tester,
  ) async {
    await pumpZ(tester, const _Parent(22), calm: true);

    await tester.tapAt(
      tester.getCenter(find.byType(DumbbellPicker)) + const Offset(74, 0),
    );
    await tester.pump();

    expect(_kg(tester), 24);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('fits 320 with large text', (tester) async {
    await pumpZ(
      tester,
      _Parent(60, onSizes: () {}),
      size: const Size(320, 700),
      textScale: 2,
      calm: true,
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });
}
