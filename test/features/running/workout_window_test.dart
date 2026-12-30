import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/minimise_drag.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/features/running/best_views.dart';
import 'package:zenith/features/running/card_face.dart';
import 'package:zenith/features/running/card_shell.dart';
import 'package:zenith/features/running/open_set.dart';
import 'package:zenith/features/running/page_tint.dart';
import 'package:zenith/features/running/running_workout_page.dart';
import 'package:zenith/features/running/window_places.dart';
import 'package:zenith/features/running/workout_row.dart';
import 'package:zenith/features/running/workout_window.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/close_layer.dart';
import 'package:zenith/ui/controls.dart';

import '../../helpers/letters.dart';
import '../../helpers/redesign_checks.dart';
import 'new_best_harness.dart';
import 'running_harness.dart';

/// Notes what the window asks of the page.
class _Page implements MinimiseDrag {
  var pulled = 0.0;
  var ends = 0;

  @override
  bool startDrag() => true;

  @override
  bool updateDrag(double delta) {
    pulled += delta;
    return pulled > 0;
  }

  @override
  void endDrag(double velocity) => ends++;
}

List<String> _names(Running page) => [
  for (final e in page.workout.exercises) e.exercise.name,
];

Future<TestGesture> _pickUp(WidgetTester tester, String name) async {
  final finger = await tester.startGesture(
    tester.getCenter(find.bySemanticsLabel('Move $name')),
  );
  await tester.pumpAndSettle();
  return finger;
}

Future<void> _drop(WidgetTester tester, TestGesture finger) async {
  await finger.up();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pumpAndSettle();
}

final _backdrop = find.byWidgetPredicate(
  (w) => w is CustomPaint && w.painter is BackdropPainter,
);

BackdropPainter _painter(WidgetTester tester) =>
    tester.widget<CustomPaint>(_backdrop).painter! as BackdropPainter;

/// The hole lies on the card, its corners stay dark.
void _expectCut(WidgetTester tester) {
  final card = tester.getRect(find.byType(CardShell));
  final hole = _painter(tester).hole()!;
  final bounds = hole.getBounds();
  for (final (actual, expected) in [
    (bounds.left, card.left),
    (bounds.top, card.top),
    (bounds.right, card.right),
    (bounds.bottom, card.bottom),
  ]) {
    expect(actual, moreOrLessEquals(expected, epsilon: 0.5));
  }
  expect(hole.contains(card.center), isTrue);
  expect(hole.contains(card.topLeft + const Offset(3, 3)), isFalse);
}

void main() {
  testWidgets('the list fades into the ground of the page at its height', (
    tester,
  ) async {
    final page = await Running.pump(tester);
    final fade = find.byWidgetPredicate(
      (widget) => widget.runtimeType.toString() == '_Fade',
    );
    final box = find.descendant(of: fade, matching: find.byType(DecoratedBox));
    final top = tester.getTopLeft(box).dy;
    final colors =
        ((tester.widget<DecoratedBox>(box).decoration as BoxDecoration)
                    .gradient!
                as LinearGradient)
            .colors;
    final context = tester.element(box);

    // In the part that has the tint, so that it matters.
    expect(top, lessThan(330));
    expect(colors.first, pageGround(context, page.workout.color, top));
    expect(
      colors.last,
      pageGround(context, page.workout.color, top + 14).withValues(alpha: 0),
    );
  });

  testWidgets('a low window raises the card over the row above it', (
    tester,
  ) async {
    tester.view.padding = const FakeViewPadding(top: 24, bottom: 48);
    Future<double> cardTop(double scale, {required double height}) async {
      await tester.pumpWidget(const SizedBox.shrink());
      await Running.pump(tester, size: Size(360, height), textScale: scale);
      return tester.getTopLeft(find.byType(FaceView)).dy;
    }

    // In a high window every card stands below the whole row above it.
    expect(await cardTop(1, height: 740), await cardTop(1, height: 1200));
    expect(
      await cardTop(2, height: 740),
      lessThan(await cardTop(2, height: 1200) - 10),
    );
  });

  testWidgets('a new set takes over the single rest', (tester) async {
    final page = await Running.pump(tester, resting: true);
    await page.tap('Incline dumbbell');
    await page.tap('Log set 1');
    expect(page.logged('Incline dumbbell'), hasLength(1));
    expect(find.text('Skip'), findsOneWidget);
    await page.tap('Overhead press');
    expect(find.text('Log set 2'), findsOneWidget);
  });

  testWidgets('after the last set the break is on the next exercise', (
    tester,
  ) async {
    final page = await Running.pump(tester);
    await page.tap('Log set 2');
    await page.tap('Skip');
    await page.tap('Log set 3');
    expect(page.openName, 'Incline dumbbell');
    expect(find.text('Skip'), findsOneWidget);

    // Looking at another one leaves it there.
    await page.tap('Lateral raise');
    expect(find.text('Skip'), findsNothing);
    final row = find.bySemanticsLabel('Incline dumbbell').first;
    expect(tester.getSemantics(row).value, endsWith(', resting'));
    await page.tap('Incline dumbbell');
    expect(find.text('Skip'), findsOneWidget);
  });

  testWidgets('one notch moves one exercise, the store follows', (
    tester,
  ) async {
    final page = await Running.pump(tester);

    await page.roll(-150);

    expect(page.openName, 'Incline dumbbell');
  });

  testWidgets('let go before the notch, it springs back', (tester) async {
    final page = await Running.pump(tester);
    final top = tester.getTopLeft(find.text('Overhead press').last);

    await page.roll(-80);

    expect(page.openName, 'Overhead press');
    expect(tester.getTopLeft(find.text('Overhead press').last), top);
  });

  testWidgets('a flick moves exactly one exercise', (tester) async {
    final page = await Running.pump(tester);

    await tester.fling(
      find.text('Overhead press').last,
      const Offset(0, -90),
      1200,
    );
    await tester.pumpAndSettle();

    expect(page.openName, 'Incline dumbbell');
  });

  testWidgets('each click over vibrates', (tester) async {
    final page = await Running.pump(tester);
    final felt = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') felt.add(call.arguments);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    await page.roll(-150);

    expect(felt, ['HapticFeedbackType.mediumImpact']);
  });

  testWidgets('dragging a number field does not move the window', (
    tester,
  ) async {
    final page = await Running.pump(tester);

    await tester.drag(find.bySemanticsLabel('Weight'), const Offset(0, -100));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    expect(page.openName, 'Overhead press');
    expect(find.text('40'), findsNothing);
  });

  testWidgets('a pull down at the very top takes the page along', (
    tester,
  ) async {
    final drag = _Page();
    await pumpZ(
      tester,
      MinimiseDragScope(drag: drag, child: const RunningWorkoutPage()),
      stores: SampleStores(variant: SampleVariant.running),
      size: const Size(390, 1000),
    );
    await tester.pumpAndSettle();

    // Not yet at the top: the window moves.
    await tester.drag(find.text('Overhead press').last, const Offset(0, 200));
    await tester.pumpAndSettle();
    expect(drag.ends, 0);
    await tester.drag(find.text('Bench press').last, const Offset(0, 100));
    await tester.pumpAndSettle();

    expect(drag.ends, 1);
    expect(drag.pulled, greaterThan(50));
  });

  testWidgets('a screen reader scrolls one exercise', (tester) async {
    final page = await Running.pump(tester);
    final semantics = tester.ensureSemantics();
    await tester.pump();

    tester.semantics.scrollUp(
      scrollable: find.semantics.byAction(SemanticsAction.scrollUp),
    );
    await tester.pumpAndSettle();

    expect(page.openName, 'Incline dumbbell');
    semantics.dispose();
  });

  testWidgets('picked up, the card folds and the row moves', (tester) async {
    final page = await Running.pump(tester);

    final finger = await _pickUp(tester, 'Lateral raise');
    expect(find.text('Set 2 of 3'), findsOneWidget);
    await finger.moveBy(const Offset(0, -76));
    await tester.pumpAndSettle();
    await _drop(tester, finger);

    expect(_names(page), [
      'Bench press',
      'Overhead press',
      'Lateral raise',
      'Incline dumbbell',
    ]);
    expect(page.openName, 'Overhead press');
    expect(find.text('Set 2 of 3'), findsNothing);
  });

  testWidgets('moved above the current one it becomes current', (tester) async {
    final page = await Running.pump(tester);

    final finger = await _pickUp(tester, 'Lateral raise');
    // Past the finished one too, which stays on top.
    await finger.moveBy(const Offset(0, -400));
    await tester.pumpAndSettle();
    await _drop(tester, finger);

    expect(_names(page)[1], 'Lateral raise');
    expect(page.openName, 'Lateral raise');
    expect(find.bySemanticsLabel('Move Bench press'), findsNothing);
  });

  testWidgets('arrow keys and screen reader actions move a row', (
    tester,
  ) async {
    final page = await Running.pump(tester);
    final semantics = tester.ensureSemantics();
    await tester.pump();

    tester.semantics.customAction(
      find.semantics.byLabel('Move Lateral raise'),
      const CustomSemanticsAction(label: 'Move up'),
    );
    await tester.pumpAndSettle();

    expect(_names(page)[2], 'Lateral raise');
    semantics.dispose();
  });

  testWidgets('with reduced motion a notch is there at once', (tester) async {
    await pumpZ(
      tester,
      const RunningWorkoutPage(),
      stores: SampleStores(variant: SampleVariant.running),
      size: const Size(390, 1000),
      calm: true,
    );
    await tester.pumpAndSettle();

    await tester.tap(find.bySemanticsLabel('Lateral raise'));
    await tester.pump();
    // The row under the card gives up the focus, which takes a frame.
    await tester.pump();
    // The way back in the header still fades in.
    await tester.pump(ZMotion.wayBack * 1.1);

    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('a low window moves the card up while a sheet is open', (
    tester,
  ) async {
    await Running.pump(tester, size: const Size(320, 568));
    final card = find.byType(CardShell);
    final before = tester.getTopLeft(card).dy;

    await tester.tap(find.bySemanticsLabel('Weight'));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(card).dy, lessThan(before));

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(card).dy, before);
  });

  testWidgets('a weight sheet asks for more room than reps', (tester) async {
    await Running.pump(tester, size: const Size(360, 700));
    final card = find.byType(CardShell);

    final top = tester.getTopLeft(find.byType(WorkoutWindow)).dy + firstTop;

    // The grid of reps needs no more than it gets, so a row stays above.
    await tester.tap(find.bySemanticsLabel('Reps'));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(card).dy, greaterThan(top));
    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Weight'));
    await tester.pumpAndSettle();

    expect(tester.getTopLeft(card).dy, closeTo(top, 0.5));
  });

  testWidgets('the row under the card takes no focus', (tester) async {
    final page = await Running.pump(tester);
    final row = find.byKey(ValueKey((page.named('Overhead press').id, false)));

    final nodes = tester.widgetList<Focus>(
      find.descendant(of: row, matching: find.byType(Focus)),
    );
    expect(nodes, isNotEmpty);
    for (var i = 0; i < 40; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final focused = FocusManager.instance.primaryFocus!.context!;
      var inside = false;
      focused.visitAncestorElements((element) {
        inside = element == tester.element(row);
        return !inside;
      });
      expect(inside, isFalse);
    }
  });

  testWidgets('a sheet darkens everything but the card', (tester) async {
    final page = await Running.pump(tester);
    expect(_backdrop, findsNothing);

    await page.tap('Weight');

    final card = tester.getRect(find.byType(CardShell));
    final size = tester.getSize(find.byType(CloseLayerHost).last);
    expect(tester.getRect(_backdrop), Offset.zero & size);
    expect(_painter(tester).color, ZColors.light.backdrop);
    expect(_painter(tester).shown.value, 1);
    _expectCut(tester);
    expect(
      _backdrop,
      paints..path(
        color: ZColors.light.backdrop,
        includes: [const Offset(2, 2), card.topLeft - const Offset(2, 2)],
        excludes: [card.center, card.topCenter + const Offset(0, 4)],
      ),
    );
  });

  testWidgets('the cut follows the card while a sheet moves it up', (
    tester,
  ) async {
    await Running.pump(tester, size: const Size(390, 760));
    final before = tester.getRect(find.byType(CardShell));

    await tester.tap(find.bySemanticsLabel('Weight'));
    // The layer is built a frame after the page.
    await tester.pump();
    await tester.pump();
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 40));
      _expectCut(tester);
    }
    await tester.pumpAndSettle();

    expect(tester.getRect(find.byType(CardShell)), isNot(before));
    _expectCut(tester);
  });

  testWidgets('with reduced motion the darkening is there and gone at once', (
    tester,
  ) async {
    await Running.pump(tester, calm: true);

    await tester.tap(find.bySemanticsLabel('Weight'));
    await tester.pump();
    await tester.pump();
    expect(_painter(tester).shown.value, 1);
    await tester.pump();
    _expectCut(tester);

    await tester.tapAt(const Offset(10, 10));
    await tester.pump();
    await tester.pump();
    expect(_backdrop, findsNothing);
  });

  testWidgets('the open wheel darkens nothing', (tester) async {
    await Running.pump(tester);
    final field = tester.getRect(find.bySemanticsLabel('Weight'));

    await tester.tapAt(field.centerRight - const Offset(24, 0));
    await tester.pumpAndSettle();

    expect(find.byType(CloseLayer), findsOne);
    expect(_backdrop, findsNothing);
  });

  testWidgets('another exercise in the break has no medal', (tester) async {
    final page = await logBench(tester);

    await page.tap('Lateral raise');

    expect(find.byType(BreakMedal), findsNothing);
  });

  testWidgets('an open row stays while the exercise is away', (tester) async {
    final page = await Running.pump(tester);
    final semantics = tester.ensureSemantics();
    await page.tap('Set 3, 40 kg × 6');

    await page.tap('Bench press');
    await page.tap('Overhead press');

    expect(find.byType(OpenSetFields), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a clock that starts in the card does not move it', (
    tester,
  ) async {
    final page = await Running.pump(
      tester,
      prepare: (stores) async {
        await stores.session.addExercise(catalogue(stores, 'Rowing machine'));
      },
    );
    await page.tap('Rowing machine');
    final card = find.bySemanticsLabel('Current exercise');
    final before = tester.getRect(card);

    await tester.tap(find.bySemanticsLabel('Start'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(tester.getRect(card).top, before.top);
    await page.stores.session.pauseCardio();
    await tester.pumpAndSettle();
  });

  testWidgets('rows are moved short, and grow again', (tester) async {
    final page = await Running.pump(
      tester,
      prepare: (stores) async {
        await stores.session.addExercise(catalogue(stores, 'Rowing machine'));
        await stores.session.startCardio(
          stores.session.current!.exercises.last.id,
        );
        await stores.session.pauseCardio();
      },
    );
    final row = find.byWidgetPredicate(
      (w) => w is WorkoutRow && w.cardio != null,
    );
    expect(tester.getSize(row).height, 112);

    final finger = await tester.startGesture(
      tester.getCenter(find.bySemanticsLabel('Move Lateral raise')),
    );
    await tester.pumpAndSettle();
    expect(tester.getSize(row).height, 68);

    await finger.up();
    await tester.pumpAndSettle();
    expect(tester.getSize(row).height, 112);
    expect(page.named('Rowing machine').isDone, isFalse);
  });

  testWidgets('a tall row fits large text on a small phone', (tester) async {
    for (final width in [360.0, 320.0]) {
      await Running.pump(
        tester,
        size: Size(width, 780),
        textScale: 2,
        calm: true,
        prepare: (stores) async {
          await stores.session.addExercise(catalogue(stores, 'Rowing machine'));
          await stores.session.startCardio(
            stores.session.current!.exercises.last.id,
          );
          await stores.session.pauseCardio();
        },
      );

      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('the letters of the card are not drawn again on the way', (
    tester,
  ) async {
    await Running.pump(tester);
    Set<int> sizes() => {for (final letters in lettersOf(tester)) letters.size};
    final before = sizes();
    final shell = find.byType(CardShell);
    final wide = tester.getRect(shell).width;
    final finger = await tester.startGesture(
      tester.getCenter(find.text('Overhead press').last),
    );
    for (var i = 0; i < 12; i++) {
      await finger.moveBy(const Offset(0, -8));
      await tester.pump(const Duration(milliseconds: 8));
    }

    // The card is smaller, its letters are not.
    expect(tester.getRect(shell).width, lessThan(wide));
    expect(sizes(), before);
    await finger.up();
    await tester.pumpAndSettle();
  });

  testWidgets('the break stays on its exercise while the finger is down', (
    tester,
  ) async {
    final page = await Running.pump(tester, resting: true);
    final card = find.bySemanticsLabel('Current exercise');
    Rect cut(Finder finder) =>
        tester.getRect(finder).intersect(tester.getRect(card));
    final skip = find.text('Skip');
    final log = find.widgetWithText(ZButton, 'Log set 1');
    expect(cut(skip).height, greaterThan(10));

    final finger = await tester.startGesture(
      tester.getTopLeft(card) + const Offset(60, 30),
    );
    for (var i = 0; i < 20; i++) {
      await finger.moveBy(const Offset(0, -10));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pump(const Duration(seconds: 1));

    // The next exercise is in the window, the finger still on the glass.
    expect(cut(log).height, greaterThan(40));
    expect(skip, findsNothing);
    expect(
      find.descendant(of: card, matching: find.byType(RestFill)),
      findsNothing,
    );

    await finger.up();
    await tester.pumpAndSettle();
    expect(cut(log).height, greaterThan(40));
    expect(page.stores.session.rest, isNotNull);
  });
}
