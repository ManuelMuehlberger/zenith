import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/home/equal_height.dart';

import '../../helpers/redesign_checks.dart';

void main() {
  testWidgets('both children are as high as the higher one', (tester) async {
    var taps = 0;
    Widget row(double gap) => SizedBox(
      width: 210,
      child: ListView(
        shrinkWrap: true,
        children: [
          EqualHeightRow(
            gap: gap,
            children: [
              ConstrainedBox(
                key: const Key('low'),
                constraints: const BoxConstraints(minHeight: 40),
              ),
              GestureDetector(
                key: const Key('high'),
                behavior: HitTestBehavior.opaque,
                onTap: () => taps++,
                child: const SizedBox(height: 90),
              ),
            ],
          ),
        ],
      ),
    );
    await pumpZ(tester, row(10));

    final low = tester.getRect(find.byKey(const Key('low')));
    final high = tester.getRect(find.byKey(const Key('high')));
    expect(low.size, const Size(100, 90));
    expect(high.left - low.right, 10);
    await tester.tap(find.byKey(const Key('high')));
    expect(taps, 1);

    await pumpZ(tester, row(20));
    expect(tester.getSize(find.byKey(const Key('low'))).width, 95);
  });

  testWidgets('the row grows with a child that changes', (tester) async {
    final height = ValueNotifier(90.0);
    addTearDown(height.dispose);
    await pumpZ(
      tester,
      SizedBox(
        width: 210,
        child: ListView(
          shrinkWrap: true,
          children: [
            EqualHeightRow(
              gap: 10,
              children: [
                ConstrainedBox(
                  key: const Key('low'),
                  constraints: const BoxConstraints(minHeight: 40),
                ),
                ValueListenableBuilder(
                  valueListenable: height,
                  builder: (context, height, _) => SizedBox(height: height),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    expect(tester.getSize(find.byKey(const Key('low'))).height, 90);

    height.value = 120;
    await tester.pump();
    expect(tester.getSize(find.byKey(const Key('low'))).height, 120);

    height.value = 60;
    await tester.pump();
    expect(tester.getSize(find.byKey(const Key('low'))).height, 60);
  });
}
