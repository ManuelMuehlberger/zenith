import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/ui/charts/medal.dart';

import '../../helpers/redesign_checks.dart';

/// The press effect paints too, but has a child.
Finder get _paint => find.descendant(
  of: find.byType(Medal),
  matching: find.byWidgetPredicate(
    (widget) => widget is CustomPaint && widget.child == null,
  ),
);

/// The front face lies over the nine discs of the edge.
PaintPattern get _turned {
  var pattern = paints;
  for (var layer = 0; layer < 9; layer++) {
    pattern = pattern
      ..circle(
        color: layer == 0 || layer == 8
            ? MedalPalette.rimEnd
            : MedalPalette.rim,
      );
  }
  return pattern..circle(color: MedalPalette.record);
}

const _turnable = Medal(
  value: '70',
  unit: 'kg',
  kind: MedalKind.record,
  size: 208,
  turnable: true,
);

void main() {
  testWidgets('a flat medal has one shadow and no edge', (tester) async {
    await pumpZ(
      tester,
      const Medal(value: '70', unit: 'kg', kind: MedalKind.record, size: 104),
    );

    expect(
      _paint,
      paints
        ..circle(y: 60)
        ..circle(color: MedalPalette.record),
    );
    expect(tester.getSize(find.byType(Medal)), const Size(104, 104));
    expect(find.bySemanticsLabel('70 kg'), findsOneWidget);
  });

  testWidgets('each kind has its colour', (tester) async {
    for (final (kind, color) in [
      (MedalKind.weeks, MedalPalette.weeks),
      (MedalKind.workouts, MedalPalette.workouts),
    ]) {
      await pumpZ(
        tester,
        Medal(value: '3', unit: 'weeks', kind: kind, size: 104),
      );

      expect(
        _paint,
        paints
          ..circle()
          ..circle(color: color),
      );
    }
  });

  testWidgets('an open medal shows how far it is', (tester) async {
    await pumpZ(
      tester,
      const Medal(
        value: '100',
        unit: 'workouts',
        kind: MedalKind.workouts,
        size: 104,
        progress: 0.5,
      ),
    );

    expect(
      _paint,
      paints
        ..circle()
        ..circle(color: MedalPalette.track)
        ..arc(color: MedalPalette.progress),
    );
  });

  testWidgets('a turned medal shows its edge', (tester) async {
    await pumpZ(
      tester,
      const Medal(
        value: '70',
        unit: 'kg',
        kind: MedalKind.record,
        size: 208,
        turn: -28,
      ),
    );

    expect(_paint, _turned);
  });

  testWidgets('a drag turns it and it runs on', (tester) async {
    await pumpZ(tester, _turnable);

    await tester.fling(find.byType(Medal), const Offset(100, 0), 800);
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpAndSettle();

    expect(_paint, paints..circle(color: MedalPalette.rimEnd));
  });

  testWidgets('with less motion a drag turns it and no more', (tester) async {
    await pumpZ(tester, _turnable, calm: true);

    await tester.fling(find.byType(Medal), const Offset(100, 0), 800);
    await tester.tap(find.byType(Medal));
    await tester.pump();

    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('a tap shows the back, also for a screen reader', (tester) async {
    await pumpZ(tester, _turnable);

    await expectAccessibleTargets(tester);
    await tester.tap(find.bySemanticsLabel('70 kg, turn it'));
    await tester.pumpAndSettle();

    expect(_paint, paints..circle(color: MedalPalette.rimEnd));
  });

  testWidgets('a new turn from outside is taken over', (tester) async {
    await pumpZ(tester, _turnable);
    await pumpZ(
      tester,
      const Medal(
        value: '70',
        unit: 'kg',
        kind: MedalKind.record,
        size: 208,
        turn: -28,
        turnable: true,
      ),
    );

    expect(_paint, _turned);
  });

  testWidgets('the first medal is ink with a 1 and no unit', (tester) async {
    await pumpZ(tester, const Medal.first(size: 104), textScale: 2);

    expect(tester.getSize(find.byType(Medal)), const Size(104, 104));
    expect(
      find.descendant(
        of: find.byType(Medal),
        matching: find.byType(CustomPaint),
      ),
      // The shadow comes first, then the disc.
      paints
        ..circle()
        ..circle(color: ZColors.light.ink),
    );
    expect(find.bySemanticsLabel(RegExp('^1')), findsNothing);
  });
}
