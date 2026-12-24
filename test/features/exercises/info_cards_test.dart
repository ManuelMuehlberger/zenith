import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/exercises/info_cards.dart';

import '../../helpers/redesign_checks.dart';

const _cards = SingleChildScrollView(
  child: Column(
    children: [
      StepsCard(['Hang from a bar.', 'Raise your legs to hip height.']),
      NoteCard('Seat on 4'),
      PictureCard('/nowhere.jpg'),
    ],
  ),
);

void main() {
  testWidgets('numbers the steps and keeps the place of a lost picture', (
    tester,
  ) async {
    await pumpZ(tester, _cards);
    await tester.pumpAndSettle();

    expect(find.text('2'), findsOneWidget);
    expect(find.text('Seat on 4'), findsOneWidget);
    expect(find.bySemanticsLabel('Picture'), findsOneWidget);
    expect(tester.getSize(find.byType(PictureCard)).height, 200);
    await expectFitsLargeText(tester, _cards);
  });
}
