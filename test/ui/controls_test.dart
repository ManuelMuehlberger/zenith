import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/ui/controls.dart';
import 'package:zenith/ui/icons.dart';

import '../helpers/redesign_checks.dart';

const _muscles = [
  ZChoice(0, 'All'),
  ZChoice(1, 'Chest'),
  ZChoice(2, 'Back'),
  ZChoice(3, 'Shoulders'),
  ZChoice(4, 'Hamstrings'),
  ZChoice(5, 'Calves'),
];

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
          ZChip('Equipment', onPressed: () => fired.add('equipment')),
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
            lessLabel: 'Fewer sets',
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
    await tester.tap(find.text('Equipment'));
    await tester.tap(find.byType(ZIconButton));
    await tester.tap(find.text('Two'));
    await tester.tap(find.text('Chest'));
    await tester.tap(find.byType(ZSwitch));
    await tester.tap(find.byType(ZGlyph).last);
    await tester.enterText(find.byType(TextField), 'Legs');

    expect(fired, [
      'main',
      'skip',
      'equipment',
      'close',
      'segment 2',
      'chip 3',
      'switch true',
      'more',
      'Legs',
    ]);
    await expectAccessibleTargets(tester);
  });

  testWidgets('with reduced motion the end state is there at once', (
    tester,
  ) async {
    var on = false;
    await expectStillWhenCalm(
      tester,
      StatefulBuilder(
        builder: (context, setState) => Column(
          children: [
            ZSwitch(
              label: 'Vibrate',
              value: on,
              onChanged: (value) => setState(() => on = value),
            ),
            ZChips<int>(choices: _muscles, selected: 5, onChanged: (_) {}),
          ],
        ),
      ),
    );

    await tester.tap(find.byType(ZSwitch));
    await tester.pump();
    await tester.pump();

    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('large text on a narrow screen fits', (tester) async {
    await expectFitsLargeText(
      tester,
      Column(
        children: [
          ZSegments<int>(
            choices: const [ZChoice(1, 'Same sets'), ZChoice(2, 'Each set')],
            selected: 1,
            hug: true,
            onChanged: (_) {},
          ),
          ZStepper(
            value: '62.5 kg',
            lessLabel: 'Less weight',
            moreLabel: 'More weight',
            onLess: () {},
            onMore: () {},
          ),
          ZStepper(
            value: '2:00',
            size: 56,
            lessLabel: 'Less rest',
            moreLabel: 'More rest',
            onLess: () {},
            onMore: () {},
          ),
          ZButton('Add exercises', icon: ZIcon.add, onPressed: () {}),
        ],
      ),
    );
  });

  testWidgets('a setting line with a stepper fits large text', (tester) async {
    await expectFitsLargeText(
      tester,
      ZSettingLine(
        title: 'Highest level',
        child: ZStepper(
          value: '20',
          valueWidth: 96,
          lessLabel: 'Lower the highest level',
          moreLabel: 'Raise the highest level',
          onLess: () {},
          onMore: () {},
        ),
      ),
    );
    await expectAccessibleTargets(tester);
  });

  testWidgets('a title breaks into lines to stay beside its control', (
    tester,
  ) async {
    Widget line(double width) => SizedBox(
      width: width,
      child: const ZSettingLine(
        title: 'Heaviest dumbbell',
        beside: 184,
        child: SizedBox(key: ValueKey('control'), width: 184, height: 44),
      ),
    );
    Finder control() => find.byKey(const ValueKey('control'));
    double titleBottom() =>
        tester.getRect(find.text('Heaviest dumbbell')).bottom;

    await pumpZ(tester, line(320));
    expect(tester.getRect(control()).top, lessThan(titleBottom()));

    // No room for the longest word: the control goes below.
    await pumpZ(tester, line(230));
    expect(tester.getRect(control()).top, greaterThan(titleBottom()));
  });
}
