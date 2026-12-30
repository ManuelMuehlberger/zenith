import 'dart:ui';

import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/plan_changes.dart';
import 'package:zenith/features/finish/keep_card.dart';
import 'package:zenith/ui/controls.dart';

import '../../helpers/dark.dart';
import 'finish_harness.dart';
import 'keep_harness.dart';
import 'package:zenith/domain/plan.dart';

const _bench = ExerciseInfo(
  id: 'bench',
  name: 'Bench press',
  kind: ExerciseKind.strength,
  equipment: Equipment.barbell,
);

void main() {
  test('each change has its second line', () {
    String line(PlanChangeKind kind, {int? sets, int? was}) => changeLine(
      PlanChange(
        kind: kind,
        exercise: _bench,
        replaced: _bench,
        sets: sets,
        was: was,
      ),
    );

    expect(line(PlanChangeKind.sets, sets: 5, was: 4), '5 sets instead of 4');
    expect(line(PlanChangeKind.added), 'Add it');
    expect(line(PlanChangeKind.removed), 'Take it out');
    expect(line(PlanChangeKind.switched), 'instead of Bench press');
    expect(
      line(PlanChangeKind.switched, sets: 5, was: 4),
      'instead of Bench press, 5 sets instead of 4',
    );
  });

  test('further warm-ups and wind-downs are named after the sets', () {
    const set = SetEntry.strength(reps: 8, kg: 40);
    String line({int? sets, int warmUps = 0, int windDowns = 0}) => changeLine(
      PlanChange(
        kind: PlanChangeKind.sets,
        exercise: _bench,
        sets: sets,
        was: 4,
        warmUps: List.filled(warmUps, set),
        windDowns: List.filled(windDowns, set),
      ),
    );

    expect(line(warmUps: 1), '1 more warm-up');
    expect(line(windDowns: 2), '2 more wind-downs');
    expect(line(sets: 5, warmUps: 1), '5 sets instead of 4, 1 more warm-up');
  });

  testWidgets('all switches are off and a row turns its own', (tester) async {
    final handle = tester.ensureSemantics();
    final page = await Finishing.pump(tester, prepare: changedToday());

    expect(find.text('Change Push day too?'), findsOneWidget);
    expect(find.text('What is on counts from now on.'), findsOneWidget);
    expect(find.text('5 sets instead of 4'), findsOneWidget);
    expect(find.text('Add it'), findsOneWidget);
    expect(find.text('Take it out'), findsOneWidget);
    List<bool> switches() => [
      for (final s in tester.widgetList<ZSwitch>(find.byType(ZSwitch))) s.value,
    ];
    expect(switches(), [false, false, false]);

    const label = 'Bench press, 5 sets instead of 4, change Push day';
    expect(
      tester.getSemantics(find.bySemanticsLabel(label)),
      matchesSemantics(
        label: label,
        hasToggledState: true,
        hasEnabledState: true,
        isEnabled: true,
        hasTapAction: true,
      ),
    );
    await tester.tap(find.text('5 sets instead of 4'));
    await tester.pumpAndSettle();
    expect(switches(), [true, false, false]);
    expect(
      tester
          .getSemantics(find.bySemanticsLabel(label))
          .flagsCollection
          .isToggled,
      Tristate.isTrue,
    );
    await tester.tap(find.byType(ZSwitch).first);
    await tester.pumpAndSettle();
    expect(switches(), [false, false, false]);
    handle.dispose();
  });

  testWidgets('more than four open in place and stay open', (tester) async {
    final page = await Finishing.pump(tester, prepare: changedToday(more: 2));

    expect(find.byType(ZSwitch), findsNWidgets(4));
    await page.tap('1 more');
    expect(find.byType(ZSwitch), findsNWidgets(5));
    expect(find.text('1 more'), findsNothing);
    await page.tap('Face pull, Add it, change Push day');

    await page.back();
    await page.open();

    final on = tester
        .widgetList<ZSwitch>(find.byType(ZSwitch))
        .where((s) => s.value);
    expect(find.byType(ZSwitch), findsNWidgets(5));
    expect(on.single.label, startsWith('Face pull'));
  });

  testWidgets('large text in the dark look cuts nothing', (tester) async {
    setPhoneDark(tester);
    await Finishing.pump(
      tester,
      prepare: changedToday(),
      size: const Size(360, 2400),
      textScale: 2,
    );

    expect(find.text('What is on counts from now on.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('large text on a narrow phone cuts nothing', (tester) async {
    await Finishing.pump(
      tester,
      prepare: changedToday(),
      size: const Size(320, 2400),
      textScale: 2,
    );

    expect(find.byType(KeepCard), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
