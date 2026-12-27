import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/minimise_drag.dart';

class _Page implements MinimiseDrag {
  @override
  bool startDrag() => true;

  @override
  bool updateDrag(double delta) => true;

  @override
  void endDrag(double velocity) {}
}

Future<MinimiseDrag?> _found(WidgetTester tester, {MinimiseDrag? page}) async {
  MinimiseDrag? found;
  final child = Builder(
    builder: (context) {
      found = MinimiseDrag.of(context);
      return const SizedBox.shrink();
    },
  );
  await tester.pumpWidget(
    page == null ? child : MinimiseDragScope(drag: page, child: child),
  );
  return found;
}

void main() {
  testWidgets('a page in the scope can be pulled', (tester) async {
    final page = _Page();

    expect(await _found(tester, page: page), page);
  });

  testWidgets('a page outside of it cannot', (tester) async {
    expect(await _found(tester), isNull);
  });

  test('only a clear way down pulls', () {
    expect(isPull(const Offset(0, pullSlop)), isTrue);
    expect(isPull(const Offset(0, pullSlop - 1)), isFalse);
    expect(isPull(const Offset(30, 45)), isTrue);
    expect(isPull(const Offset(-40, 45)), isFalse);
    expect(isPull(const Offset(0, -100)), isFalse);
  });
}
