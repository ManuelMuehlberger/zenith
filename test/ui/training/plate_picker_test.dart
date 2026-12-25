import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/ui/training/plate_drawings.dart';
import 'package:zenith/ui/training/plate_face.dart';
import 'package:zenith/ui/training/plate_picker.dart';
import 'package:zenith/ui/training/plates.dart';

import '../../helpers/redesign_checks.dart';

const lbInKg = 0.45359237;

/// A page that keeps the weight and the tapped plates, as the workout does.
class _Parent extends StatefulWidget {
  const _Parent(this.rig, {required this.kg, this.off = const []});
  final PlateRig rig;
  final double kg;
  final List<double> off;

  @override
  State<_Parent> createState() => _ParentState();
}

class _ParentState extends State<_Parent> {
  late double kg = widget.kg;
  List<double>? plates;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(20),
    child: PlatePicker(
      rig: widget.rig,
      kg: kg,
      unit: WeightUnit.kg,
      off: widget.off,
      kept: plates,
      onPlates: (next) => plates = next,
      onChanged: (next) => setState(() => kg = next),
    ),
  );
}

_ParentState _state(WidgetTester tester) => tester.state(find.byType(_Parent));

PlatesShown _shown(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((paint) => paint.painter)
    .whereType<BarDrawing>()
    .single
    .plates;

Future<void> _tap(WidgetTester tester, String label) async {
  await tester.tap(find.bySemanticsLabel(label));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('plates stay as they were tapped', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpZ(tester, const _Parent(PlateRig.bar, kg: 20));

    for (var i = 0; i < 3; i++) {
      await _tap(tester, 'Add two 10 kg plates');
    }

    expect(_state(tester).kg, 80);
    expect(_state(tester).plates, [10, 10, 10]);
    expect(find.text('10, 10 and 10 on each side, bar 20 kg'), findsOneWidget);
    await _tap(tester, 'Take the outer plates off');
    expect(_state(tester).plates, [10, 10]);
    expect(_state(tester).kg, 60);
    semantics.dispose();
  });

  testWidgets('the plates are grouped by size, and only the new one drops', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pumpZ(tester, const _Parent(PlateRig.bar, kg: 20));
    await _tap(tester, 'Add two 20 kg plates');
    await _tap(tester, 'Add two 10 kg plates');

    await tester.tap(find.bySemanticsLabel('Add two 20 kg plates'));
    await tester.pump();

    final shown = _shown(tester);
    expect(shown.load, [20, 20, 10]);
    // The second 20, not the 10 that moved outwards.
    expect([for (var i = 0; i < 3; i++) shown.away(i)], [0, 30, 0]);
    await tester.pumpAndSettle();
    expect(_state(tester).plates, [20, 20, 10]);
    expect(find.text('20, 20 and 10 on each side, bar 20 kg'), findsOneWidget);
    await _tap(tester, 'Take the outer plates off');
    expect(_state(tester).plates, [20, 20]);
    semantics.dispose();
  });

  testWidgets('15 kg is offered once it is switched on', (tester) async {
    final semantics = tester.ensureSemantics();
    final off = const Profile(name: 'Alex').platesOffKg;
    await pumpZ(tester, _Parent(PlateRig.bar, kg: 50, off: off));

    expect(find.bySemanticsLabel('Add two 15 kg plates'), findsNothing);
    expect(find.text('10 and 5 on each side, bar 20 kg'), findsOneWidget);
    // A new page, so that nothing of the one before is left.
    await tester.pumpWidget(const SizedBox());
    await pumpZ(tester, const _Parent(PlateRig.sled, kg: 0));
    await _tap(tester, 'Add two 15 kg plates');
    expect(_state(tester).kg, 30);
    semantics.dispose();
  });

  for (final (width, off, rows) in [
    (358.0, <double>[], [4, 3]),
    (288.0, <double>[], [4, 3]),
    (358.0, <double>[15], [6]),
    (288.0, <double>[15], [3, 3]),
  ]) {
    testWidgets('${7 - off.length} buttons in $rows at $width wide', (
      tester,
    ) async {
      await pumpZ(
        tester,
        _Parent(PlateRig.bar, kg: 20, off: off),
        // The page has 20 on both sides of the picker.
        size: Size(width + 40, 800),
      );

      final buttons = [
        for (var i = 0; i < 7 - off.length; i++)
          tester.getRect(find.byType(PlateFace).at(i)),
      ];
      final tops = {for (final button in buttons) button.top};
      expect([
        for (final top in tops) buttons.where((b) => b.top == top).length,
      ], rows);
      for (final button in buttons) {
        expect(button.width, greaterThanOrEqualTo(48));
        expect(button.width, buttons.first.width);
      }
      for (final top in tops) {
        final row = buttons.where((b) => b.top == top);
        expect(
          (row.first.left + row.last.right) / 2,
          closeTo(width / 2 + 20, 0.5),
        );
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the empty bar says so', (tester) async {
    await pumpZ(tester, const _Parent(PlateRig.bar, kg: 20));

    expect(find.text('No plates, bar 20 kg'), findsOneWidget);
  });

  testWidgets('a lighter bar is not called 20 kg', (tester) async {
    await pumpZ(tester, const _Parent(PlateRig.bar, kg: 10));

    expect(find.text('Lighter than the 20 kg bar'), findsOneWidget);
  });

  testWidgets('a plate that is switched off is not offered', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpZ(
      tester,
      const _Parent(PlateRig.bar, kg: 70, off: [25, 2.5, 1.25]),
    );

    expect(find.bySemanticsLabel('Add two 25 kg plates'), findsNothing);
    expect(find.bySemanticsLabel('Add two 20 kg plates'), findsOneWidget);
    expect(find.text('20 and 5 on each side, bar 20 kg'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a sled has no bar and counts both sides', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpZ(tester, const _Parent(PlateRig.sled, kg: 140));

    await _tap(tester, 'Add two 10 kg plates');

    expect(_state(tester).kg, 160);
    expect(find.textContaining('each side'), findsNothing);
    semantics.dispose();
  });

  testWidgets('a belt starts at 0 and takes single plates', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpZ(tester, const _Parent(PlateRig.belt, kg: 0));

    await _tap(tester, 'Add a 10 kg plate');
    await _tap(tester, 'Add a 2.5 kg plate');

    expect(_state(tester).kg, 12.5);
    expect(find.text('Your body weight is not included'), findsOneWidget);
    await _tap(tester, 'Take the last plate off');
    expect(_state(tester).kg, 10);
    semantics.dispose();
  });

  testWidgets('stops at the most that can be written', (tester) async {
    final values = <double>[];
    await pumpZ(
      tester,
      PlatePicker(
        rig: PlateRig.bar,
        kg: 995 * lbInKg,
        unit: WeightUnit.lb,
        onChanged: values.add,
      ),
    );

    await tester.tap(find.text('45'));

    expect(values, isEmpty);
  });

  testWidgets('buttons are large enough on 320, and large text fits', (
    tester,
  ) async {
    await pumpZ(tester, const _Parent(PlateRig.bar, kg: 100));
    await expectAccessibleTargets(tester);

    await pumpZ(
      tester,
      const _Parent(PlateRig.belt, kg: 40),
      size: const Size(320, 700),
      textScale: 2,
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
