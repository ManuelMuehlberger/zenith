import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/controls.dart';

import '../../helpers/contrast.dart';
import '../../helpers/redesign_checks.dart';

const _muscles = [
  ZChoice(0, 'All'),
  ZChoice(1, 'Chest'),
  ZChoice(2, 'Back'),
  ZChoice(3, 'Shoulders'),
  ZChoice(4, 'Hamstrings'),
  ZChoice(5, 'Calves'),
];

Finder _semantics(String label) => find.bySemanticsLabel(label);

void main() {
  testWidgets('hugging segments measure as wide as they are', (tester) async {
    Widget segments() => ZSegments<int>(
      choices: const [ZChoice(1, 'kg'), ZChoice(2, 'Kilograms and more')],
      selected: 1,
      hug: true,
      onChanged: (_) {},
    );
    Size track() => tester.getSize(
      find
          .descendant(
            of: find.byType(ZSegments<int>),
            matching: find.byType(Container),
          )
          .first,
    );

    await pumpZ(tester, Center(child: segments()));
    final alone = track();
    await pumpZ(tester, Center(child: IntrinsicWidth(child: segments())));

    expect(track().height, alone.height);
    expect(
      tester.getSize(find.byType(IntrinsicWidth)).width,
      closeTo(alone.width, 1),
    );
  });

  testWidgets('the selected chip scrolls into view', (tester) async {
    var selected = 5;
    late StateSetter update;
    await pumpZ(
      tester,
      StatefulBuilder(
        builder: (context, setState) {
          update = setState;
          return SizedBox(
            width: 200,
            child: ZChips<int>(
              choices: _muscles,
              selected: selected,
              onChanged: (_) {},
            ),
          );
        },
      ),
    );
    await tester.pumpAndSettle();
    final row = tester.getRect(find.byType(ZChips<int>));
    Rect chip(String label) =>
        tester.getRect(find.widgetWithText(ZChip, label));

    expect(chip('Calves').right, moreOrLessEquals(row.right, epsilon: 0.5));

    update(() => selected = 0);
    await tester.pumpAndSettle();

    expect(chip('All').left, moreOrLessEquals(row.left, epsilon: 0.5));

    update(() => selected = 3);
    await tester.pumpAndSettle();

    final middle = _muscles[3].label;
    expect(
      chip(middle).center.dx,
      moreOrLessEquals(row.center.dx, epsilon: 0.5),
    );
  });

  testWidgets('semantics report selected, on, off and disabled', (
    tester,
  ) async {
    await pumpZ(
      tester,
      Column(
        children: [
          ZSegments<int>(
            choices: const [ZChoice(1, 'One'), ZChoice(2, 'Two')],
            selected: 1,
            onChanged: (_) {},
          ),
          ZChips<int>(choices: _muscles, selected: 1, onChanged: (_) {}),
          ZSwitch(label: 'Vibrate', value: true, onChanged: (_) {}),
          ZSwitch(label: 'Level', value: false, onChanged: (_) {}),
          const ZRadio(selected: true),
          const ZButton('Give it a name', onPressed: null),
        ],
      ),
    );

    for (final (label, selected) in [('One', true), ('Two', false)]) {
      expect(
        tester.getSemantics(_semantics(label)),
        isSemantics(hasSelectedState: true, isSelected: selected),
      );
    }
    expect(
      tester.getSemantics(_semantics('Chest')),
      isSemantics(hasSelectedState: true, isSelected: true),
    );
    for (final (label, on) in [('Vibrate', true), ('Level', false)]) {
      expect(
        tester.getSemantics(_semantics(label)),
        isSemantics(hasToggledState: true, isToggled: on, isButton: false),
      );
    }
    expect(
      tester.getSemantics(find.byType(ZRadio)),
      isSemantics(hasCheckedState: true, isChecked: true),
    );
    expect(
      tester.getSemantics(_semantics('Give it a name')),
      isSemantics(hasEnabledState: true, isEnabled: false),
    );
  });

  testWidgets('the knob of a switch can be seen on both tracks in dark', (
    tester,
  ) async {
    for (final on in [false, true]) {
      await pumpZ(
        tester,
        ZSwitch(label: 'Sound', value: on, onChanged: (_) {}),
        dark: true,
      );
      await tester.pumpAndSettle();

      final [track, knob] = [
        for (final box in tester.widgetList<DecoratedBox>(
          find.descendant(
            of: find.byType(ZSwitch),
            matching: find.byType(DecoratedBox),
          ),
        ))
          switch (box.decoration) {
            ShapeDecoration(:final color) => color!,
            BoxDecoration(:final color) => color!,
            _ => fail('no colour'),
          },
      ];
      expect(contrastOf(knob, track), greaterThan(3));
      expect(contrastOf(track, ZColors.dark.card), greaterThan(2.5));
    }
  });

  testWidgets('what is chosen stays white on dark in both appearances', (
    tester,
  ) async {
    for (final dark in [false, true]) {
      await pumpZ(
        tester,
        ZSegments<int>(
          choices: const [ZChoice(1, 'kg'), ZChoice(2, 'lb')],
          selected: 1,
          onDark: true,
          onChanged: (_) {},
        ),
        dark: dark,
      );
      await tester.pumpAndSettle();
      Color text(String label) =>
          tester.widget<Text>(find.text(label)).style!.color!;

      expect(contrastOf(text('kg'), ZColors.dark.paper), greaterThan(15));
      expect(
        contrastOf(text('lb'), ZColors.dark.trainingRaised),
        greaterThan(7),
      );
    }
  });

  testWidgets('the selected chip can say that it is open', (tester) async {
    final semantics = tester.ensureSemantics();
    for (final open in [true, false]) {
      await pumpZ(
        tester,
        ZChips<int>(
          choices: const [ZChoice(1, 'Back'), ZChoice(2, 'Quads')],
          selected: 1,
          expanded: open,
          onChanged: (_) {},
        ),
      );
      await tester.pumpAndSettle();

      expect(
        tester.getSemantics(find.bySemanticsLabel('Back')),
        isSemantics(hasExpandedState: true, isExpanded: open),
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('Quads')),
        isSemantics(hasExpandedState: false),
      );
      expect(
        tester.widget<AnimatedRotation>(find.byType(AnimatedRotation)).turns,
        open ? 0.5 : 0,
      );
    }
    semantics.dispose();
  });
}
