import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/ui/training/stack_picker.dart';

import '../../helpers/redesign_checks.dart';

const lbInKg = 0.45359237;

class _Parent extends StatefulWidget {
  const _Parent({
    this.kg = 45,
    this.unit = WeightUnit.kg,
    this.equipment = Equipment.machine,
    this.room = double.infinity,
  });
  final double room;
  final double kg;
  final WeightUnit unit;
  final Equipment equipment;

  @override
  State<_Parent> createState() => _ParentState();
}

class _ParentState extends State<_Parent> {
  late double kg = widget.kg;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(20),
    child: StackPicker(
      equipment: widget.equipment,
      kg: kg,
      unit: widget.unit,
      room: widget.room,
      onChanged: (next) => setState(() => kg = next),
    ),
  );
}

double _kg(WidgetTester tester) =>
    tester.state<_ParentState>(find.byType(_Parent)).kg;

/// The middle of the plate that is [above] places above the pinned 45.
Offset _plate(WidgetTester tester, int above) {
  final stack = tester.getRect(find.byType(ListView));
  return Offset(stack.center.dx, stack.top + 6 + 8 * 21 + 10 - above * 21);
}

void main() {
  testWidgets('a tap on a plate moves the pin', (tester) async {
    await pumpZ(tester, const _Parent());

    await tester.tapAt(_plate(tester, 3));
    await tester.pumpAndSettle();

    expect(_kg(tester), 30);
  });

  testWidgets('the small weights come on top of the pin', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpZ(tester, const _Parent());

    await tester.tap(find.bySemanticsLabel('+ 2.5'));
    await tester.pumpAndSettle();
    expect(_kg(tester), 47.5);
    await tester.tapAt(_plate(tester, 1));
    await tester.pumpAndSettle();
    expect(_kg(tester), 42.5);
    await tester.tap(find.bySemanticsLabel('Exact'));
    await tester.pumpAndSettle();
    expect(_kg(tester), 40);
    semantics.dispose();
  });

  testWidgets('the handle of the pin can be dragged', (tester) async {
    await pumpZ(tester, const _Parent());
    final stack = tester.getRect(find.byType(ListView));
    final handle = Offset(stack.right - 30, stack.top + 6 + 8 * 21 + 10);

    await tester.dragFrom(handle, const Offset(0, 90));
    await tester.pumpAndSettle();

    expect(_kg(tester), greaterThan(45));
    expect(_kg(tester) % 5, 0);
  });

  testWidgets('a screen reader moves the pin a plate', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpZ(tester, const _Parent());
    final stack = tester.getSemantics(find.bySemanticsLabel('Weight stack'));

    expect(stack.value, '45 kg');
    expect(stack.increasedValue, '50 kg');
    expect(stack.decreasedValue, '40 kg');
    stack.owner!.performAction(stack.id, SemanticsAction.increase);
    await tester.pumpAndSettle();
    expect(_kg(tester), 50);
    semantics.dispose();
  });

  testWidgets('a heavy weight is scrolled to', (tester) async {
    await pumpZ(tester, const _Parent(kg: 260));
    await tester.pumpAndSettle();

    final position = tester
        .state<ScrollableState>(find.byType(Scrollable))
        .position;
    expect(position.pixels, greaterThan(500));
  });

  testWidgets('pounds offer 2.5 and 5', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpZ(
      tester,
      const _Parent(
        kg: 50 * lbInKg,
        unit: WeightUnit.lb,
        equipment: Equipment.cable,
      ),
    );

    await tester.tap(find.bySemanticsLabel('+ 5'));
    await tester.pumpAndSettle();

    expect(_kg(tester), closeTo(55 * lbInKg, 1e-9));
    semantics.dispose();
  });

  testWidgets('fits 320 with large text', (tester) async {
    await pumpZ(
      tester,
      const _Parent(),
      size: const Size(320, 700),
      textScale: 2,
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('its buttons are large enough', (tester) async {
    await pumpZ(tester, const _Parent());

    await expectAccessibleTargets(tester);
  });

  testWidgets('down never goes up, and the pin reaches no plate', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    SemanticsNode node() =>
        tester.getSemantics(find.bySemanticsLabel('Weight stack'));
    Future<double> step(SemanticsAction action) async {
      node().owner!.performAction(node().id, action);
      await tester.pumpAndSettle();
      return _kg(tester);
    }

    await pumpZ(tester, const _Parent(kg: 5));
    expect(node().value, '5 kg');
    expect(node().decreasedValue, '0 kg');
    expect(await step(SemanticsAction.decrease), 0);
    expect(node().decreasedValue, '0 kg');
    expect(await step(SemanticsAction.decrease), 0);
    expect(await step(SemanticsAction.increase), 5);

    // Only a small weight, without a plate.
    await pumpZ(tester, const SizedBox());
    await pumpZ(tester, const _Parent(kg: 2.5));
    expect(node().decreasedValue, '2.5 kg');
    expect(await step(SemanticsAction.decrease), 2.5);

    // Between two plates.
    await pumpZ(tester, const SizedBox());
    await pumpZ(tester, const _Parent(kg: 7));
    expect(node().decreasedValue, '5 kg');
    expect(await step(SemanticsAction.decrease), 5);
    semantics.dispose();
  });

  testWidgets('a drag above the first plate takes all plates off', (
    tester,
  ) async {
    await pumpZ(tester, const _Parent(kg: 10));
    final stack = tester.getRect(find.byType(ListView));
    final handle = Offset(stack.right - 30, stack.top + 6 + 21 + 10);

    await tester.dragFrom(handle, const Offset(0, -120));
    await tester.pumpAndSettle();
    expect(_kg(tester), 0);

    await tester.dragFrom(
      Offset(handle.dx, stack.top + 2),
      const Offset(0, 45),
    );
    await tester.pumpAndSettle();
    expect(_kg(tester), greaterThan(0));
  });

  testWidgets('gets shorter to fit, with the pin in sight', (tester) async {
    await pumpZ(tester, const _Parent(kg: 120, room: 330));

    expect(
      tester.getSize(find.byType(StackPicker)).height,
      lessThanOrEqualTo(330),
    );
    final stack = tester.getRect(find.byType(ListView));
    final offset = tester
        .state<ScrollableState>(find.byType(Scrollable))
        .position
        .pixels;
    // The top of the 24th plate.
    final pin = stack.top + 6 + 23 * 21 - offset;
    expect(pin, inInclusiveRange(stack.top, stack.bottom - 21));
  });
}
