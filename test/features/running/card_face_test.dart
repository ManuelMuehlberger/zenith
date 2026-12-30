import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/running/card_face.dart';

import '../../helpers/redesign_checks.dart';

void main() {
  test('is as high as its three parts', () {
    const face = CardFace(
      head: 60,
      body: 200,
      foot: 96,
      title: SizedBox.shrink(),
      content: SizedBox.shrink(),
    );

    expect(face.height, 356);
    // Without an open set there is nothing it must show.
    expect(face.least, 0);
  });

  testWidgets('the name has its options, a large enough target', (
    tester,
  ) async {
    var opened = 0;
    var names = 0;
    await pumpZ(
      tester,
      ColoredBox(
        color: Colors.black,
        child: CardTitle(
          name: 'Bench press',
          onOptions: () => opened++,
          onOpen: () => names++,
        ),
      ),
    );

    await tester.tap(find.bySemanticsLabel('Exercise options'));

    expect(opened, 1);
    expect(names, 0);
    final name = find.bySemanticsLabel('Bench press, open exercise');
    await tester.tap(name);
    expect(names, 1);
    expect(tester.getSize(name).height, greaterThanOrEqualTo(44));
    await expectAccessibleTargets(tester);
  });

  testWidgets('a card that is still growing does not overflow', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);

    await pumpZ(
      tester,
      SizedBox(
        height: 100,
        child: FaceView(
          face: const CardFace(
            head: 80,
            body: 200,
            foot: 96,
            title: SizedBox.shrink(),
            content: SizedBox.shrink(),
          ),
          scroll: scroll,
        ),
      ),
    );

    expect(tester.takeException(), isNull);
  });

  testWidgets('the name can have a line below and a mark beside', (
    tester,
  ) async {
    await pumpZ(
      tester,
      CardTitle(
        name: 'Press',
        onOptions: () {},
        onOpen: () {},
        below: const Text('Best 60 kg'),
        beside: const Text('mark'),
      ),
    );

    expect(find.text('Best 60 kg'), findsOneWidget);
    expect(find.text('mark'), findsOneWidget);
  });
}
