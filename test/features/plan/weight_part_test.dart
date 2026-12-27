import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/features/plan/weight_part.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/controls.dart';

import '../../helpers/contrast.dart';
import '../../helpers/dark.dart';
import '../../helpers/redesign_checks.dart';

Finder _tile(WeightWay way) => find.bySemanticsLabel(way.label);

Widget _part(List<WeightWay> chosen, {WeightWay way = WeightWay.last}) =>
    Material(
      child: SingleChildScrollView(
        child: WeightPart(
          way: way,
          onWay: chosen.add,
          caption: 'What you lifted last',
          next: '80 kg',
        ),
      ),
    );

void main() {
  testWidgets('three ways, one of them chosen, and next time', (tester) async {
    final semantics = tester.ensureSemantics();
    final chosen = <WeightWay>[];
    await pumpZ(tester, _part(chosen));

    for (final way in WeightWay.values) {
      expect(
        tester.getSemantics(_tile(way)),
        isSemantics(
          label: way.label,
          isButton: true,
          isSelected: way == WeightWay.last,
          isInMutuallyExclusiveGroup: true,
        ),
      );
    }
    expect(find.text('Next time'), findsOneWidget);
    expect(find.text('80 kg'), findsOneWidget);
    expect(find.text('What you lifted last'), findsOneWidget);
    await tester.tap(_tile(WeightWay.climbs));
    expect(chosen, [WeightWay.climbs]);
    await expectAccessibleTargets(tester);
    semantics.dispose();
  });

  testWidgets('with large text the pictures stand below each other', (
    tester,
  ) async {
    await pumpZ(tester, _part([]), textScale: 2, size: const Size(320, 800));

    final tops = [
      for (final way in WeightWay.values) tester.getTopLeft(_tile(way)),
    ];
    expect(tops.map((at) => at.dx).toSet(), hasLength(1));
    expect(tops[1].dy, greaterThan(tops[0].dy));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the range sheet keeps "From" at most "To"', (tester) async {
    final ranges = <(int, int)>[];
    await pumpZ(
      tester,
      Builder(
        builder: (context) => GestureDetector(
          onTap: () => showRangeSheet(
            context,
            from: 8,
            to: 9,
            most: 10,
            onChanged: (from, to) => ranges.add((from, to)),
          ),
          child: const Text('open'),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    Future<void> press(String label) async {
      await tester.tap(find.bySemanticsLabel(label));
      await tester.pumpAndSettle();
    }

    await press('More reps, from');
    await press('More reps, from');
    await press('More reps, to');
    await press('More reps, to');

    expect(ranges, [(9, 9), (9, 10)]);
    await press('Done');
    expect(find.text('From'), findsNothing);
  });

  testWidgets('the sheet of the ways takes large text and dark', (
    tester,
  ) async {
    await pumpZ(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () =>
              unawaited(showWaysSheet(context, from: 6, to: 10, step: '5 lb')),
          child: const Text('Explain'),
        ),
      ),
      textScale: 2,
      size: const Size(360, 800),
      dark: true,
      calm: true,
    );

    await tester.tap(find.text('Explain'));
    await tester.pumpAndSettle();

    expect(find.textContaining('5 lb heavier with 6 reps'), findsOneWidget);
    expect(tester.takeException(), isNull);
    expectTextsRead(tester, find.byType(BottomSheet));
    await expectAccessibleTargets(tester);
  });

  testWidgets('the button to explain is there only with the pictures', (
    tester,
  ) async {
    var asked = 0;
    Widget part({required bool pictures}) => Material(
      child: WeightPart(
        way: WeightWay.last,
        onWay: pictures ? (_) {} : null,
        onInfo: () => asked++,
      ),
    );
    await pumpZ(tester, part(pictures: true));
    // Its room is the gap to the pictures.
    expect(
      tester.getTopLeft(_tile(WeightWay.last)).dy,
      tester.getBottomLeft(find.bySemanticsLabel('What the three mean')).dy,
    );
    expect(find.byType(ZInfoButton), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('What the three mean'));
    expect(asked, 1);
    await expectAccessibleTargets(tester);

    await pumpZ(tester, part(pictures: false));
    expect(find.bySemanticsLabel('What the three mean'), findsNothing);
  });

  testWidgets('the pictures and words read in dark', (tester) async {
    await pumpZ(tester, _part([]), dark: true);

    expectTextsRead(tester, find.byType(WeightPart));
    Color ground(WeightWay way) =>
        groundsOf(tester, find.text(way.label)).single;
    final chosen = ground(WeightWay.last);
    expect(ground(WeightWay.fixed), ground(WeightWay.climbs));
    expect(contrastOf(chosen, ground(WeightWay.fixed)), greaterThan(10));
    // The grey bars of the workouts before are on both.
    for (final way in WeightWay.values) {
      expect(contrastOf(ZColors.dark.dashed, ground(way)), greaterThan(2.7));
    }
  });
}
