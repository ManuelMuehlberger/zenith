import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/ui/filled_column.dart';

const _first = Key('first');
const _second = Key('second');

Future<void> _pump(WidgetTester tester, {double least = 0, int fills = 0}) =>
    tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: least),
            child: FilledColumn(
              fills: fills,
              gap: 10,
              children: const [
                ColoredBox(
                  key: _first,
                  color: Color(0xFF000000),
                  child: SizedBox(height: 100),
                ),
                ColoredBox(
                  key: _second,
                  color: Color(0xFF000000),
                  child: SizedBox(height: 50),
                ),
              ],
            ),
          ),
        ),
      ),
    );

void main() {
  testWidgets('gives the room that is left to one child', (tester) async {
    await _pump(tester, least: 400);

    expect(tester.getSize(find.byKey(_first)), const Size(800, 340));
    expect(tester.getRect(find.byKey(_second)).top, 350);
    expect(tester.getRect(find.byKey(_second)).bottom, 400);

    await _pump(tester, least: 300, fills: 1);

    expect(tester.getSize(find.byKey(_first)).height, 100);
    expect(tester.getSize(find.byKey(_second)).height, 190);
  });

  testWidgets('is higher than asked for when it has to be', (tester) async {
    await _pump(tester, least: 120);

    expect(tester.getSize(find.byType(FilledColumn)).height, 160);
    expect(tester.getSize(find.byKey(_first)).height, 100);
  });
}
