import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/workouts/slip.dart';

void main() {
  testWidgets('grows from its edge to all of its content', (tester) async {
    final reveal = AnimationController(vsync: tester);
    addTearDown(reveal.dispose);
    var taps = 0;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 200,
            child: Slip(
              reveal: reveal,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => taps++,
                child: const SizedBox(height: 142, child: Text('content')),
              ),
            ),
          ),
        ),
      ),
    );
    double height() => tester.getSize(find.byType(Slip)).height;

    expect(height(), Slip.edge);
    expect(find.text('content'), findsNothing);

    reveal.value = 0.5;
    await tester.pump();
    expect(height(), 92);
    await tester.tapAt(const Offset(10, 120));
    expect(taps, 0);
    await tester.tapAt(const Offset(10, 60));
    expect(taps, 1);

    reveal.value = 1;
    await tester.pump();
    expect(height(), 142);
  });
}
