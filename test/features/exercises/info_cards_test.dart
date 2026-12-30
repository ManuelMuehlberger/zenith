import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/features/exercises/info_cards.dart';
import 'package:zenith/ui/surfaces.dart';

import '../../helpers/dark.dart';
import '../../helpers/redesign_checks.dart';

const _steps = ['Hang from a bar.', 'Raise your legs to hip height.'];
const _cards = SingleChildScrollView(
  child: Column(
    children: [
      StepsCard(_steps),
      NoteCard('Seat on 4'),
      PictureCard('/nowhere.jpg'),
      ChartStartsCard(),
    ],
  ),
);

void main() {
  testWidgets('the equipment is read once and fits in dark', (tester) async {
    await pumpZ(
      tester,
      const ZCard(child: EquipmentRow(Equipment.bodyweight)),
      dark: true,
    );

    expect(find.bySemanticsLabel('Bodyweight\nWhat you need'), findsOneWidget);
    expectTextsRead(tester, find.byType(EquipmentRow));
    await expectFitsLargeText(tester, const EquipmentRow(Equipment.dumbbell));
  });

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

  testWidgets('steps that can fold show only their title until a tap', (
    tester,
  ) async {
    var open = false;
    final card = StatefulBuilder(
      builder: (context, setState) => StepsCard(
        _steps,
        open: open,
        onToggle: () => setState(() => open = !open),
      ),
    );
    await pumpZ(tester, Column(children: [card]));

    expect(find.text('1'), findsNothing);
    expect(find.text(_steps.first), findsNothing);
    expect(tester.getSize(find.byType(StepsCard)).height, 60);

    await tester.tap(find.text('How to'));
    await tester.pumpAndSettle();
    expect(find.text(_steps.first), findsOneWidget);

    await tester.tap(find.text('How to'));
    await tester.pumpAndSettle();
    expect(find.text(_steps.first), findsNothing);
  });

  testWidgets('says where the chart will be, also in dark', (tester) async {
    await pumpZ(
      tester,
      inDark(
        Builder(
          builder: (context) => ColoredBox(
            color: Theme.of(context).scaffoldBackgroundColor,
            child: const ChartStartsCard(),
          ),
        ),
      ),
    );

    expectTextsRead(tester, find.byType(ChartStartsCard));
  });
}
