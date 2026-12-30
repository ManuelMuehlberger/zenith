import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../helpers/dark.dart';
import '../../helpers/medals.dart';
import '../../helpers/redesign_checks.dart';
import 'new_best_harness.dart';
import 'package:zenith/ui/close_layer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/running/card_face.dart';
import 'package:zenith/features/running/card_shell.dart';
import 'package:zenith/features/running/workout_row.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/controls.dart';

import 'running_harness.dart';

double _filled(WidgetTester tester) => tester
    .widget<FractionallySizedBox>(
      find.descendant(
        of: find.byType(RestFill),
        matching: find.byType(FractionallySizedBox),
      ),
    )
    .widthFactor!;

final _backdrop = find.byWidgetPredicate(
  (w) => w is CustomPaint && w.painter is BackdropPainter,
);

BackdropPainter _painter(WidgetTester tester) =>
    tester.widget<CustomPaint>(_backdrop).painter! as BackdropPainter;

/// What [filter] makes of [color], as it is drawn.
Future<int> _filtered(ColorFilter filter, Color color) async {
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawRect(
    const Rect.fromLTWH(0, 0, 1, 1),
    Paint()
      ..color = color
      ..colorFilter = filter,
  );
  final image = await recorder.endRecording().toImage(1, 1);
  final bytes = (await image.toByteData())!;
  return 0xFF000000 | bytes.getUint32(0) >> 8;
}

void main() {
  testWidgets('the folded card and a dark row draw the icon alike', (
    tester,
  ) async {
    final page = await Running.pump(tester);
    await pumpZ(
      tester,
      CurrentRow(exercise: page.workout.exercises.last, second: 'Set 1'),
    );

    expect(
      tester.widget<ColorFiltered>(find.byType(ColorFiltered)).colorFilter,
      onDarkPicture(ZColors.light),
    );
  });

  for (final dark in [false, true]) {
    testWidgets('folded, the square of the icon becomes the raised one of the '
        'card, ${dark ? 'dark' : 'light'}', (tester) async {
      final page = await Running.pump(tester);
      await pumpZ(
        tester,
        inDark(
          CurrentRow(exercise: page.workout.exercises.last, second: 'Set 1'),
          dark: dark,
        ),
      );
      final z = dark ? ZColors.dark : ZColors.light;
      final filter = tester
          .widget<ColorFiltered>(find.byType(ColorFiltered))
          .colorFilter;

      await tester.runAsync(() async {
        for (final (from, to) in [
          (z.fill, z.trainingRaised),
          (z.ink, z.onNight),
        ]) {
          final drawn = Color(await _filtered(filter, from));
          for (final (a, b) in [
            (drawn.r, to.r),
            (drawn.g, to.g),
            (drawn.b, to.b),
          ]) {
            expect(a, closeTo(b, 1.5 / 255));
          }
        }
      });
    });
  }

  testWidgets('the filling shrinks with the rest', (tester) async {
    final page = await Running.pump(tester, resting: true);
    expect(_filled(tester), closeTo(72 / 120, 0.01));
    final fill = tester.widget<ColoredBox>(
      find.descendant(
        of: find.byType(RestFill),
        matching: find.byType(ColoredBox),
      ),
    );
    expect(fill.color, RunningPalette.restFill);

    await page.pass(const Duration(seconds: 36));

    expect(_filled(tester), closeTo(36 / 120, 0.01));
  });

  testWidgets('only the exercise in the card is read and touched', (
    tester,
  ) async {
    await Running.pump(tester);

    expect(find.bySemanticsLabel('Current exercise'), findsOneWidget);
    expect(find.bySemanticsLabel('Exercise options'), findsOneWidget);
    // Its name is read once, as the way to its page.
    expect(
      find.bySemanticsLabel(RegExp('^Overhead press, open exercise')),
      findsOneWidget,
    );
  });

  testWidgets('the darkening is cut with the corners of the card', (
    tester,
  ) async {
    final page = await Running.pump(tester);

    await page.tap('Weight');

    final drawn = tester.widget<ClipRRect>(
      find
          .descendant(
            of: find.byType(CardShell),
            matching: find.byType(ClipRRect),
          )
          .first,
    );
    expect(_painter(tester).dim.corners, drawn.borderRadius);
  });

  testWidgets('with a new best the filling covers only the time', (
    tester,
  ) async {
    await logBench(tester);

    final card = tester.getRect(find.bySemanticsLabel('Current exercise'));
    final fill = tester.getRect(find.byType(RestFill));
    expect(fill.height, lessThan(card.height / 2));
    expect(fill.bottom, closeTo(card.bottom, 1));
  });

  testWidgets('between two sets to log the button stands still', (
    tester,
  ) async {
    await Running.pump(tester);
    final card = find.bySemanticsLabel('Current exercise');
    final button = find.byType(ZButton);
    Offset below() =>
        tester.getRect(card).bottomCenter - tester.getRect(button).bottomCenter;
    final still = below();
    expect(find.text('Log set 2'), findsOneWidget);

    final finger = await tester.startGesture(
      tester.getTopLeft(card) + const Offset(60, 30),
    );
    var between = false;
    for (var i = 0; i < 20; i++) {
      await finger.moveBy(const Offset(0, -10));
      await tester.pump(const Duration(milliseconds: 16));
      between |= find.byType(FaceView).evaluate().length == 2;
      expect(button, findsOneWidget);
      expect(below().dy, closeTo(still.dy, 2));
    }

    expect(between, isTrue);
    // It is the one of the next exercise by now.
    expect(find.text('Log set 1'), findsOneWidget);
    await finger.up();
    await tester.pumpAndSettle();
  });

  testWidgets('the filling rolls as the break buttons do', (tester) async {
    await Running.pump(tester, resting: true);
    final card = find.bySemanticsLabel('Current exercise');
    // The row of the exercise below has a filling of its own.
    final fill = find.descendant(of: card, matching: find.byType(RestFill));
    final skip = find.text('Skip');
    final rest = tester.getRect(fill);
    expect(rest, tester.getRect(card));
    // Both hang at the bottom of the card, whose height changes on the way.
    final apart = rest.bottom - tester.getCenter(skip).dy;

    final finger = await tester.startGesture(
      tester.getTopLeft(card) + const Offset(60, 30),
    );
    var moved = 0.0;
    for (var i = 0; i < 20 && fill.evaluate().isNotEmpty; i++) {
      await finger.moveBy(const Offset(0, -10));
      await tester.pump(const Duration(milliseconds: 16));
      if (fill.evaluate().isEmpty) break;
      final now = tester.getRect(fill);
      // The card gets a bit smaller on the way.
      final scale = now.width / rest.width;
      expect(now.bottom - tester.getCenter(skip).dy, closeTo(apart * scale, 1));
      moved = math.max(moved, tester.getRect(card).top - now.top);
    }

    expect(moved, greaterThan(40));
    await finger.up();
    await tester.pumpAndSettle();
  });
}
