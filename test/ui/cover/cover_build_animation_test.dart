import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/ui/cover.dart';

import '../../helpers/cover_picture.dart';
import '../../helpers/redesign_checks.dart';

const _target = Rect.fromLTWH(244, 86, 116, 116);

CoverSpec _spec(CoverStyle style, int sets, {CoverColor? color}) => CoverSpec(
  style: style,
  color: color ?? CoverColor.orange,
  exercises: [
    CoverExercise(family: CoverFamily.back, sets: sets, firstReps: 8),
  ],
);

class _Run {
  var done = 0;
  final sets = <int>[];

  Widget of(CoverSpec spec, {Rect? card, Rect target = _target}) =>
      CoverBuildAnimation(
        spec: spec,
        target: target,
        card: card,
        onDone: () => done++,
        onSet: sets.add,
      );
}

Future<void> _show(WidgetTester tester, Widget child, {bool calm = false}) =>
    pumpZ(tester, SizedBox(width: 390, height: 844, child: child), calm: calm);

Future<void> _after(WidgetTester tester, int milliseconds) =>
    tester.pump(Duration(milliseconds: milliseconds));

void main() {
  test('starts to move after the lead, the sets and the pause', () {
    Duration of(int sets) =>
        CoverBuildAnimation.shrinkStartOf(_spec(CoverStyle.mosaic, sets));

    expect(of(1), const Duration(milliseconds: 420 + 120 + 750));
    expect(of(15), const Duration(milliseconds: 420 + 15 * 100 + 750));
    expect(of(40), const Duration(milliseconds: 420 + 40 * 55 + 750));
  });

  for (final sets in [1, 40]) {
    testWidgets('builds $sets sets one by one and ends once', (tester) async {
      final run = _Run();
      final spec = _spec(CoverStyle.mosaic, sets);
      final shrinkStart = CoverBuildAnimation.shrinkStartOf(spec);
      await _show(tester, run.of(spec));
      await tester.pump();

      await _after(tester, 419);
      expect(run.sets, isEmpty);
      await _after(tester, shrinkStart.inMilliseconds - 419);
      expect(run.sets.last, sets);
      expect(run.done, 0);
      await _after(tester, 601);
      await tester.pump();

      expect(run.done, 1);
      expect(tester.hasRunningAnimations, isFalse);
      expect(tester.getRect(find.byType(WorkoutCover)).size, _target.size);
    });
  }

  testWidgets('paints every style and colour along the way', (tester) async {
    for (final style in CoverStyle.values) {
      for (final color in CoverColor.values) {
        await tester.pumpWidget(const SizedBox());
        final run = _Run();
        await _show(
          tester,
          run.of(
            _spec(style, 4, color: color),
            card: const Rect.fromLTWH(12, 68, 366, 229),
          ),
        );
        await tester.pump();
        for (var i = 0; i < 40; i++) {
          await _after(tester, 90);
        }
        expect(tester.takeException(), isNull);
        expect(run.done, 1);
      }
    }
  });

  testWidgets('draws a stripe of the braid from left to right', (tester) async {
    await _show(
      tester,
      RepaintBoundary(child: _Run().of(_spec(CoverStyle.braid, 1))),
    );
    await tester.pump();
    // The lead, the wait for the first set and half of its way.
    await _after(tester, 420 + 120 + 150);

    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find
          .ancestor(
            of: find.byType(CoverBuildAnimation),
            matching: find.byType(RepaintBoundary),
          )
          .first,
    );
    final data = (await tester.runAsync(() async {
      final image = await boundary.toImage();
      return (await image.toByteData(), image.width);
    }))!;
    // Whether the orange stripe crosses the column at [x] of the cover.
    bool isDrawn(double x) {
      final column = (60 + 270 * x).round();
      return [
        for (var y = 180; y < 400; y++)
          data.$1!.getUint8((y * data.$2 + column) * 4),
      ].any((red) => red > 200);
    }

    expect(isDrawn(0.2), isTrue);
    expect(isDrawn(0.8), isFalse);
    await tester.pumpAndSettle();
  });

  testWidgets('a tap skips to the end', (tester) async {
    final run = _Run();
    await _show(tester, run.of(_spec(CoverStyle.bloom, 6)));
    await _after(tester, 500);

    await tester.tap(find.byType(CoverBuildAnimation));
    await tester.pump();

    expect(run.done, 1);
    expect(run.sets.last, 6);
    expect(tester.hasRunningAnimations, isFalse);
    expect(tester.getSize(find.byType(WorkoutCover)), _target.size);
  });

  testWidgets('does not start again when it is rebuilt', (tester) async {
    final run = _Run();
    await _show(tester, run.of(_spec(CoverStyle.horizon, 3)));
    await tester.pump();
    await _after(tester, 1000);

    await _show(
      tester,
      run.of(_spec(CoverStyle.horizon, 3), target: _target.translate(-20, 0)),
    );
    await _after(tester, 1600);
    await tester.pump();

    expect(run.done, 1);
    expect(run.sets, [3]);
  });

  testWidgets('with reduced motion the end is there at once', (tester) async {
    final run = _Run();

    await _show(tester, run.of(_spec(CoverStyle.rings, 5)), calm: true);
    await tester.pump();

    expect(tester.hasRunningAnimations, isFalse);
    expect(run.done, 1);
    expect(run.sets, [5]);
    expect(tester.getRect(find.byType(WorkoutCover)).size, _target.size);
  });

  testWidgets('can be skipped by screen readers', (tester) async {
    final run = _Run();
    await _show(tester, run.of(_spec(CoverStyle.mosaic, 5)));

    await expectAccessibleTargets(tester);
    await tester.pumpAndSettle();
  });

  testWidgets('uncovers an own picture set by set and ends on it', (
    tester,
  ) async {
    final folder = Directory.systemTemp.createTempSync('zenith_cover');
    addTearDown(() {
      folder.deleteSync(recursive: true);
      imageCache.clear();
    });
    writeCoverPicture('${folder.path}/cover_a.bmp');
    final run = _Run();
    const spec = CoverSpec(
      style: CoverStyle.mosaic,
      color: CoverColor.orange,
      exercises: [
        CoverExercise(family: CoverFamily.back, sets: 4, firstReps: 8),
      ],
      image: 'cover_a.bmp',
    );
    await _show(
      tester,
      CoverFolder(folderOf: () => folder.path, child: run.of(spec)),
    );
    for (var round = 0; round < 5; round++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }

    await _after(tester, 700);
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();

    expect(run.done, 1);
    expect(tester.widget<WorkoutCover>(find.byType(WorkoutCover)).spec, spec);
  });

  testWidgets('a gold piece pauses longer and leaves no gold behind', (
    tester,
  ) async {
    final spec = _spec(CoverStyle.rings, 1);
    const gold = (exercise: 0, set: 0);

    expect(
      CoverBuildAnimation.shrinkStartOf(spec, gold: gold),
      const Duration(milliseconds: 420 + 120 + 1600),
    );
    expect(
      CoverBuildAnimation.builtAfter(spec),
      const Duration(milliseconds: 420 + 120 + 300),
    );
    var done = 0;
    await _show(
      tester,
      CoverBuildAnimation(
        spec: spec,
        target: _target,
        gold: gold,
        onDone: () => done++,
      ),
    );
    await _after(tester, 1500);
    expect(done, 0);
    await tester.pumpAndSettle();

    expect(done, 1);
    expect(find.byType(WorkoutCover), findsOneWidget);
  });

  testWidgets('fills the screen with the card of the appearance', (
    tester,
  ) async {
    for (final (dark, tones) in [
      (false, CoverTones.light),
      (true, CoverTones.dark),
    ]) {
      await pumpZ(
        tester,
        SizedBox(
          width: 390,
          height: 844,
          key: ValueKey(dark),
          child: _Run().of(_spec(CoverStyle.rings, 4, color: CoverColor.peach)),
        ),
        dark: dark,
      );
      await tester.pump(const Duration(milliseconds: 300));

      expect(
        find.descendant(
          of: find.byType(CoverBuildAnimation),
          matching: find.byType(CustomPaint),
        ),
        paints..rrect(color: tones.looks[1].background),
      );
      await tester.pumpAndSettle();
    }
  });
}
