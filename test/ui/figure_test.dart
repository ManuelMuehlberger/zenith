import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/ui/figure.dart';
import 'package:zenith/ui/figure/geometry.dart';

import '../helpers/redesign_checks.dart';

Widget _figure({
  FigureShape shape = FigureShape.male,
  FigureSide side = FigureSide.front,
  Map<Muscle, MuscleTone> tones = const {},
  Muscle? selected,
  ValueChanged<Muscle>? onTap,
  bool onDark = false,
  double height = 392,
  String label = 'Front of the body',
}) => SizedBox(
  width: height * 180 / 392,
  height: height,
  child: BodyFigure(
    shape: shape,
    side: side,
    tones: tones,
    selected: selected,
    onTap: onTap,
    onDark: onDark,
    semanticLabel: label,
  ),
);

/// A point of the view box on the screen, for a figure 392 high.
Offset _onScreen(WidgetTester tester, Offset view) =>
    tester.getTopLeft(find.byType(BodyFigure)) + view + const Offset(90, 0);

final _drawing = find.descendant(
  of: find.byType(BodyFigure),
  matching: find.byType(CustomPaint),
);

/// Any path filled with [color].
PaintPattern _fills(Color color) => paints
  ..something(
    (method, arguments) =>
        method == #drawPath &&
        (arguments[1] as Paint).color.toARGB32() == color.toARGB32(),
  );

double _scaleX(WidgetTester tester) => tester
    .widget<Transform>(
      find.descendant(
        of: find.byType(BodyFigure),
        matching: find.byType(Transform),
      ),
    )
    .transform
    .storage
    .first;

void main() {
  test('tones follow the share of the largest amount', () {
    expect(
      tonesFor({
        Muscle.chest: 10,
        Muscle.back: 8,
        Muscle.core: 7.9,
        Muscle.quads: 3.5,
        Muscle.calves: 3.4,
        Muscle.glutes: 0,
      }),
      {
        Muscle.chest: MuscleTone.strong,
        Muscle.back: MuscleTone.strong,
        Muscle.core: MuscleTone.medium,
        Muscle.quads: MuscleTone.medium,
        Muscle.calves: MuscleTone.light,
        Muscle.glutes: MuscleTone.none,
      },
    );
    expect(tonesFor({Muscle.chest: 0}), {Muscle.chest: MuscleTone.none});
  });

  testWidgets('paints the parts in order', (tester) async {
    await pumpZ(
      tester,
      _figure(
        shape: FigureShape.female,
        tones: const {Muscle.shoulders: MuscleTone.strong},
      ),
    );

    // Eight muscles in the order of body.json, then an empty ponytail.
    expect(
      _drawing,
      paints
        ..path(color: FigureTones.inLight.ponytail)
        ..path(color: FigureTones.inLight.body)
        ..path(color: FigureTones.inLight.detail)
        ..path(color: FigureTones.inLight.none)
        ..path(color: FigureTones.inLight.none)
        ..path(color: FigureTones.inLight.strong)
        ..path(color: FigureTones.inLight.none)
        ..path(color: FigureTones.inLight.none)
        ..path(color: FigureTones.inLight.none)
        ..path(color: FigureTones.inLight.none)
        ..path(color: FigureTones.inLight.none)
        ..path(color: FigureTones.inLight.hair)
        ..path(color: FigureTones.inLight.ponytail),
    );
  });

  test('paintFigure lays the muscles between body and hair', () {
    final geometry = FigureGeometry.of(FigureShape.female, FigureSide.back);
    final order = <String>[];
    expect(
      (Canvas canvas) =>
          paintFigure(canvas, geometry, muscles: () => order.add('muscles')),
      paints
        ..path(color: FigureTones.inLight.ponytail)
        ..path(color: FigureTones.inLight.body)
        ..path(color: FigureTones.inLight.detail)
        ..path(color: FigureTones.inLight.hair)
        ..path(color: FigureTones.inLight.ponytail),
    );
    expect(order, isNotEmpty);
    expect(figureFill(MuscleTone.strong), FigureTones.inLight.strong);
    expect(figureFill(MuscleTone.none, onDark: true), FigurePalette.noneOnDark);
  });

  testWidgets('has its own tones on dark and glows a main muscle', (
    tester,
  ) async {
    await pumpZ(
      tester,
      _figure(tones: const {Muscle.chest: MuscleTone.main}, onDark: true),
    );

    expect(
      _drawing,
      paints
        ..path(color: FigurePalette.ponytailOnDark)
        ..path(color: FigurePalette.bodyOnDark)
        ..path(color: FigurePalette.detailOnDark)
        ..path(color: FigurePalette.glowOnDark)
        ..path(color: FigurePalette.main)
        ..path(color: FigurePalette.noneOnDark),
    );
  });

  testWidgets('outlines the selected muscle', (tester) async {
    await pumpZ(tester, _figure(selected: Muscle.chest));

    expect(
      _drawing,
      paints..something(
        (method, arguments) =>
            method == #drawPath &&
            (arguments[1] as Paint).style == PaintingStyle.stroke &&
            (arguments[1] as Paint).strokeWidth == 2,
      ),
    );
  });

  testWidgets('taps reach a muscle and its near surroundings', (tester) async {
    final tapped = <Muscle>[];
    await pumpZ(tester, _figure(onTap: tapped.add));
    final biceps = FigureGeometry.of(
      FigureShape.male,
      FigureSide.front,
    ).muscles[Muscle.biceps]!.getBounds();

    await tester.tapAt(_onScreen(tester, const Offset(20, 92)));
    await tester.tapAt(_onScreen(tester, Offset(biceps.right + 6, 135)));
    await tester.tapAt(_onScreen(tester, const Offset(0, 25)));
    await tester.tapAt(_onScreen(tester, const Offset(70, 178)));

    expect(tapped, [Muscle.chest, Muscle.biceps, Muscle.forearms]);
  });

  testWidgets('taps follow a box of another shape', (tester) async {
    Muscle? tapped;
    await pumpZ(
      tester,
      SizedBox(
        width: 300,
        height: 196,
        child: BodyFigure(
          shape: FigureShape.male,
          side: FigureSide.front,
          tones: const {},
          onTap: (muscle) => tapped = muscle,
          semanticLabel: 'Front',
        ),
      ),
    );
    final box = tester.getRect(find.byType(BodyFigure));

    await tester.tapAt(box.topCenter + const Offset(20, 92) / 2);

    expect(tapped, Muscle.chest);
  });

  testWidgets('every muscle is a button with name and state', (tester) async {
    final semantics = tester.ensureSemantics();
    Muscle? tapped;
    await pumpZ(
      tester,
      _figure(
        tones: const {
          Muscle.chest: MuscleTone.main,
          Muscle.biceps: MuscleTone.helper,
        },
        selected: Muscle.core,
        onTap: (muscle) => tapped = muscle,
        label: 'Chest 7 sets, Back 11 sets',
      ),
    );

    expect(find.bySemanticsLabel('Chest 7 sets, Back 11 sets'), findsOneWidget);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Chest')),
      matchesSemantics(
        label: 'Chest',
        value: 'Main',
        isButton: true,
        hasSelectedState: true,
        hasTapAction: true,
      ),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Biceps')),
      isSemantics(value: 'Helps, counts half'),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Core')),
      isSemantics(isSelected: true),
    );
    expect(find.bySemanticsLabel('Triceps'), findsNothing);
    tester.semantics.tap(find.semantics.byLabel('Quads'));
    expect(tapped, Muscle.quads);
    semantics.dispose();
  });

  testWidgets('without taps there is the label only', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpZ(tester, _figure(label: 'Chest 7 sets'));

    expect(find.bySemanticsLabel('Chest 7 sets'), findsOneWidget);
    expect(find.bySemanticsLabel('Chest'), findsNothing);
    semantics.dispose();
  });

  testWidgets('has targets of 44 with labels', (tester) async {
    await pumpZ(tester, _figure(height: 304, onTap: (_) {}));

    await expectAccessibleTargets(tester);
  });

  testWidgets('a muscle can be picked with the keyboard', (tester) async {
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    addTearDown(
      () => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic,
    );
    final tapped = <Muscle>[];
    await pumpZ(tester, _figure(onTap: tapped.add));

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(_drawing, findsNWidgets(2));
    expect(
      _drawing.last,
      paints..path(style: PaintingStyle.stroke, strokeWidth: 3),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);

    expect(tapped, hasLength(1));
  });

  testWidgets('colours fade', (tester) async {
    await pumpZ(tester, _figure());
    await pumpZ(
      tester,
      _figure(tones: const {Muscle.chest: MuscleTone.strong}),
    );

    await tester.pump(const Duration(milliseconds: 100));
    // Halfway: the chest is neither grey nor dark orange.
    expect(_drawing, isNot(_fills(FigureTones.inLight.strong)));
    expect(
      _drawing,
      paints..something((method, arguments) {
        if (method != #drawPath) return false;
        final red = (arguments[1] as Paint).color.r;
        return red < FigureTones.inLight.none.r - 0.01 &&
            red > FigureTones.inLight.strong.r + 0.005 &&
            (arguments[1] as Paint).color.g < FigureTones.inLight.none.g - 0.2;
      }),
    );
    await tester.pumpAndSettle();
    expect(_drawing, _fills(FigureTones.inLight.strong));
  });

  testWidgets('turns in 300 ms', (tester) async {
    await pumpZ(tester, _figure());
    expect(_scaleX(tester), 1);
    await pumpZ(tester, _figure(side: FigureSide.back));

    await tester.pump(const Duration(milliseconds: 100));
    expect(_scaleX(tester), inExclusiveRange(0.05, 1));
    await tester.pump(const Duration(milliseconds: 201));
    expect(_scaleX(tester), 1);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('reduced motion changes at once', (tester) async {
    await pumpZ(tester, _figure(), calm: true);
    await pumpZ(
      tester,
      _figure(
        side: FigureSide.back,
        tones: const {Muscle.back: MuscleTone.strong},
      ),
      calm: true,
    );

    expect(tester.hasRunningAnimations, isFalse);
    expect(_scaleX(tester), 1);
    expect(_drawing, _fills(FigureTones.inLight.strong));
  });

  testWidgets('the turn button says which side it shows', (tester) async {
    var taps = 0;
    await pumpZ(
      tester,
      FigureTurnButton(side: FigureSide.front, onTap: () => taps++),
    );

    await tester.tap(find.bySemanticsLabel('Show the back'));
    expect(taps, 1);
    await expectAccessibleTargets(tester);

    await pumpZ(tester, FigureTurnButton(side: FigureSide.back, onTap: () {}));
    expect(find.bySemanticsLabel('Show the front'), findsOneWidget);
  });

  testWidgets('takes colours and words of its own for a muscle', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    const own = Color(0xFF123456);
    await pumpZ(
      tester,
      SizedBox(
        width: 180,
        height: 392,
        child: BodyFigure(
          shape: FigureShape.male,
          side: FigureSide.front,
          tones: const {},
          fills: const {Muscle.chest: own},
          values: const {Muscle.chest: '+12%'},
          onTap: (_) {},
          semanticLabel: 'Front',
        ),
      ),
    );

    expect(_drawing, _fills(own));
    expect(
      tester.getSemantics(find.bySemanticsLabel('Chest')),
      isSemantics(value: '+12%'),
    );
    semantics.dispose();
  });

  testWidgets('fades to the colours of another appearance', (tester) async {
    Widget figure({bool onDark = false}) =>
        _figure(tones: const {Muscle.chest: MuscleTone.strong}, onDark: onDark);
    await pumpZ(tester, figure());
    await pumpZ(tester, figure(), dark: true);
    // The theme changes halfway through its 200 ms, then the muscles fade.
    await tester.pump(const Duration(milliseconds: 110));
    await tester.pump(const Duration(milliseconds: 100));
    expect(_drawing, isNot(_fills(FigureTones.inLight.strong)));
    expect(_drawing, isNot(_fills(FigureTones.inDark.strong)));
    expect(_drawing, _fills(FigureTones.inDark.body));

    await tester.pumpAndSettle();
    expect(_drawing, _fills(FigureTones.inDark.strong));
    expect(_drawing, _fills(FigureTones.inDark.none));

    // On the surfaces that are dark in both, nothing changes.
    await pumpZ(tester, figure(onDark: true), dark: true);
    await tester.pumpAndSettle();
    expect(_drawing, _fills(FigureTones.onDark.strong));
    expect(_drawing, _fills(FigureTones.onDark.body));
  });

  testWidgets('paints a split muscle part by part', (tester) async {
    await pumpZ(
      tester,
      const Center(
        child: SizedBox(
          width: 180,
          height: 392,
          child: BodyFigure(
            shape: FigureShape.male,
            side: FigureSide.back,
            tones: {},
            partTones: {MusclePart.lats: MuscleTone.main},
            selected: Muscle.back,
            selectedPart: MusclePart.lats,
            semanticLabel: 'Back of the body',
          ),
        ),
      ),
    );

    expect(_drawing, _fills(figureFill(MuscleTone.main)));
  });

  testWidgets('a tap on the chosen muscle picks the part', (tester) async {
    final muscles = <Muscle>[];
    final parts = <MusclePart>[];
    Future<void> pump(Muscle? selected) => pumpZ(
      tester,
      Center(
        child: SizedBox(
          width: 180,
          height: 392,
          child: BodyFigure(
            shape: FigureShape.male,
            side: FigureSide.back,
            tones: const {},
            selected: selected,
            onTap: muscles.add,
            onTapPart: parts.add,
            semanticLabel: 'Back of the body',
          ),
        ),
      ),
    );
    final lats = FigureGeometry.of(
      FigureShape.male,
      FigureSide.back,
    ).parts[MusclePart.lats]!;
    // The right one of the two shapes of the lats.
    final box = Path.combine(
      PathOperation.intersect,
      lats,
      Path()..addRect(const Rect.fromLTRB(0, 0, 90, 392)),
    ).getBounds();

    await pump(null);
    await tester.tapAt(_onScreen(tester, box.center));
    expect(muscles, [Muscle.back]);
    expect(parts, isEmpty);

    await pump(Muscle.back);
    await tester.tapAt(_onScreen(tester, box.center));
    expect(muscles, [Muscle.back]);
    expect(parts, [MusclePart.lats]);
  });
}
