import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/minimise_drag.dart';

/// Notes what the list asks of the page.
class _Page implements MinimiseDrag {
  _Page({this.takes = true});
  final bool takes;
  var pulled = 0.0;
  final ends = <double>[];

  @override
  bool startDrag() => takes;

  @override
  bool updateDrag(double delta) {
    pulled = (pulled + delta).clamp(0, double.infinity);
    return pulled > 0;
  }

  @override
  void endDrag(double velocity) => ends.add(velocity);
}

Future<ScrollController> _pump(
  WidgetTester tester,
  _Page page, {
  double rows = 30,
}) async {
  late final MinimiseScrollController controller;
  controller = MinimiseScrollController(
    () => MinimiseDrag.of(controller.position.context.storageContext),
  );
  addTearDown(controller.dispose);
  await tester.pumpWidget(
    MaterialApp(
      home: MinimiseDragScope(
        drag: page,
        child: SingleChildScrollView(
          controller: controller,
          physics: const AlwaysScrollableScrollPhysics(),
          child: SizedBox(height: rows * 50, width: 200),
        ),
      ),
    ),
  );
  return controller;
}

void main() {
  testWidgets('a pull at the top moves the page', (tester) async {
    final page = _Page();
    final list = await _pump(tester, page);

    await tester.fling(
      find.byType(SingleChildScrollView),
      const Offset(0, 100),
      1000,
    );
    await tester.pumpAndSettle();

    expect(page.pulled, greaterThan(50));
    // Down is positive, as the finger moved.
    expect(page.ends.single, greaterThan(500));
    expect(list.offset, 0);
  });

  testWidgets('a short list can be pulled too', (tester) async {
    final page = _Page();
    await _pump(tester, page, rows: 1);

    await tester.drag(find.byType(SingleChildScrollView), const Offset(0, 100));
    await tester.pumpAndSettle();

    expect(page.pulled, greaterThan(50));
  });

  testWidgets('a scrolled list only scrolls, also past its top', (
    tester,
  ) async {
    final page = _Page();
    final list = await _pump(tester, page);
    list.jumpTo(40);

    await tester.drag(find.byType(SingleChildScrollView), const Offset(0, 200));
    await tester.pumpAndSettle();

    expect(page.ends, isEmpty);
    expect(list.offset, 0);
  });

  testWidgets('a page that cannot move leaves the list as it is', (
    tester,
  ) async {
    final page = _Page(takes: false);
    final list = await _pump(tester, page);

    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -100),
    );
    await tester.drag(find.byType(SingleChildScrollView), const Offset(0, 300));
    await tester.pumpAndSettle();

    expect(page.ends, isEmpty);
    expect(list.offset, 0);
  });

  testWidgets('pushed back to the top the finger scrolls again', (
    tester,
  ) async {
    final page = _Page();
    final list = await _pump(tester, page);

    final finger = await tester.startGesture(const Offset(100, 100));
    await finger.moveBy(const Offset(0, 30));
    await finger.moveBy(const Offset(0, 30));
    await finger.moveBy(const Offset(0, -100));
    await finger.moveBy(const Offset(0, -50));
    await finger.up();
    await tester.pumpAndSettle();

    expect(page.ends.first, 0);
    expect(list.offset, greaterThan(0));
  });
}
