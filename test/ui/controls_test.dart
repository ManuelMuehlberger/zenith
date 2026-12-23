import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/ui/controls.dart';
import 'package:zenith/ui/icons.dart';

import '../helpers/redesign_checks.dart';

void main() {
  testWidgets('every control fires its callback', (tester) async {
    final fired = <String>[];
    final text = TextEditingController();
    addTearDown(text.dispose);
    await pumpZ(
      tester,
      Column(
        children: [
          ZButton('Main', onPressed: () => fired.add('main')),
          ZSmallButton('Skip', onPressed: () => fired.add('skip')),
          ZIconButton(
            ZIcon.close,
            label: 'Close',
            onPressed: () => fired.add('close'),
          ),
          ZSegments<int>(
            choices: const [ZChoice(1, 'One'), ZChoice(2, 'Two')],
            selected: 1,
            onChanged: (value) => fired.add('segment $value'),
          ),
          ZChips<int>(
            choices: const [ZChoice(3, 'Chest')],
            selected: 3,
            onChanged: (value) => fired.add('chip $value'),
          ),
          ZSwitch(
            label: 'Vibrate',
            value: false,
            onChanged: (value) => fired.add('switch $value'),
          ),
          ZStepper(
            value: '3',
            lessLabel: 'Less sets',
            moreLabel: 'More sets',
            onLess: null,
            onMore: () => fired.add('more'),
          ),
          ZTextField(
            label: 'Name',
            controller: text,
            onChanged: (value) => fired.add(value),
          ),
        ],
      ),
    );

    await tester.tap(find.text('Main'));
    await tester.tap(find.text('Skip'));
    await tester.tap(find.byType(ZIconButton));
    await tester.tap(find.text('Two'));
    await tester.tap(find.text('Chest'));
    await tester.tap(find.byType(ZSwitch));
    await tester.tap(find.byType(ZGlyph).last);
    await tester.enterText(find.byType(TextField), 'Legs');

    expect(fired, [
      'main',
      'skip',
      'close',
      'segment 2',
      'chip 3',
      'switch true',
      'more',
      'Legs',
    ]);
    await expectAccessibleTargets(tester);
  });

  testWidgets('the button has its final height', (tester) async {
    await pumpZ(tester, const ZButton('Give it a name', onPressed: null));

    expect(tester.getSize(find.byType(ZButton)), const Size(390, 56));
  });
}
