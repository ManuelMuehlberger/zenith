import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/routes.dart';
import 'package:zenith/app/running_route.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/features/running/running_workout_page.dart';
import 'package:zenith/ui/navigation.dart';

import 'running_shell_harness.dart';

final Finder _page = find.byType(RunningWorkoutPage);

/// On the header, beside its buttons.
const _header = Offset(120, 30);

/// Pulls from [from] by [distance] without a fling.
Future<void> _pull(WidgetTester tester, Offset from, double distance) async {
  await tester.timedDragFrom(
    from,
    Offset(0, distance),
    const Duration(seconds: 2),
  );
  await tester.pumpAndSettle();
}

Future<SampleStores> _open(WidgetTester tester, {bool calm = false}) async {
  final stores = await pumpShell(tester, calm: calm);
  // Without a rest the card has its fields.
  stores.session.skipRest();
  await openFromBar(tester);
  return stores;
}

/// Drags like a real finger, in small steps. Big jumps would pass the slop of
/// every recognizer at once and hide which one of them wins.
Future<void> _slide(WidgetTester tester, Offset from, double distance) async {
  const step = 2.5;
  final finger = await tester.startGesture(from);
  var time = Duration.zero;
  for (var way = step; way <= distance.abs(); way += step) {
    time += const Duration(milliseconds: 16);
    await finger.moveBy(Offset(0, step * distance.sign), timeStamp: time);
    await tester.pump(const Duration(milliseconds: 16));
  }
  await tester.pump(const Duration(seconds: 1));
  await finger.up(timeStamp: time + const Duration(seconds: 1));
  await tester.pumpAndSettle();
}

/// The number of the exercise in the card.
int _current(SampleStores stores) {
  final workout = stores.session.current!;
  return workout.exercises.indexWhere((e) => e.id == workout.currentExerciseId);
}

/// Rolls the first exercise into the card, which is the top of the window.
Future<void> _toTop(WidgetTester tester) async {
  await tester.tap(find.bySemanticsLabel('Bench press'));
  await tester.pumpAndSettle();
}

/// The name in the card, above the hidden row of the same exercise.
Offset _card(WidgetTester tester) =>
    tester.getCenter(find.text('Bench press').last);

void main() {
  testWidgets('comes up out of the bar', (tester) async {
    await pumpShell(tester);
    final bar = tester.getRect(find.byType(ZRunningBar));

    await tester.tap(find.byType(ZRunningBar));
    // The first frame of a route is not shown.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));

    expect(pageTop(tester), moreOrLessEquals(bar.top, epsilon: 8));
    await tester.pump(const Duration(milliseconds: 60));
    expect(pageTop(tester), lessThan(bar.top));
    expect(pageTop(tester), greaterThan(0));

    await tester.pumpAndSettle();
    expect(pageTop(tester), 0);
  });

  testWidgets('the arrow takes it back down into the bar', (tester) async {
    await _open(tester);

    await tester.tap(find.bySemanticsLabel('Minimise workout'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));

    expect(pageTop(tester), greaterThan(0));
    expect(tester.getTopLeft(_page).dx, 0);
    await tester.pumpAndSettle();
    expect(_page, findsNothing);
    expect(find.byType(ZRunningBar), findsOneWidget);
  });

  testWidgets('the system back button takes it down', (tester) async {
    await _open(tester);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(_page, findsNothing);
  });

  testWidgets('follows the finger and returns from a short pull', (
    tester,
  ) async {
    await _open(tester);

    final finger = await tester.startGesture(_header);
    await finger.moveBy(const Offset(0, 40));
    await tester.pump();
    final start = pageTop(tester);
    await finger.moveBy(const Offset(0, 100));
    await tester.pump();

    expect(pageTop(tester) - start, moreOrLessEquals(100, epsilon: 1));
    await tester.pump(const Duration(seconds: 1));
    await finger.up();
    await tester.pumpAndSettle();
    expect(pageTop(tester), 0);
    expect(_page, findsOneWidget);
  });

  testWidgets('a finger catches the page that is still coming up', (
    tester,
  ) async {
    await pumpShell(tester);
    await tester.tap(find.byType(ZRunningBar));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    final caught = pageTop(tester);
    expect(caught, greaterThan(100));

    final finger = await tester.startGesture(Offset(120, caught + 40));
    await finger.moveBy(const Offset(0, 40));
    await finger.moveBy(const Offset(0, 80));
    await tester.pump(const Duration(seconds: 1));
    // It stays under the finger instead of going on up.
    expect(pageTop(tester), greaterThan(caught + 70));
    await finger.up();
    await tester.pumpAndSettle();

    expect(_page, findsNothing);
  });

  testWidgets('the back gesture does not jump a page that is coming up', (
    tester,
  ) async {
    await pumpShell(tester);
    await tester.tap(find.byType(ZRunningBar));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    final before = pageTop(tester);

    await backGesture(tester, 'startBackGesture', progress: 0);
    await backGesture(tester, 'updateBackGestureProgress', progress: 0.1);

    expect(pageTop(tester), lessThanOrEqualTo(before));
    await backGesture(tester, 'cancelBackGesture');
    await tester.pumpAndSettle();
    expect(pageTop(tester), 0);
  });

  testWidgets('a long pull of the header minimises', (tester) async {
    await _open(tester);

    await _pull(tester, _header, 300);

    expect(_page, findsNothing);
  });

  testWidgets('a short fling of the header minimises', (tester) async {
    await _open(tester);

    await tester.flingFrom(_header, const Offset(0, 150), 1500);
    await tester.pumpAndSettle();

    expect(_page, findsNothing);
  });

  testWidgets('a short slow pull, a twitch and a slant keep the page', (
    tester,
  ) async {
    await _open(tester);
    await _toTop(tester);

    for (final from in [_header, _card(tester)]) {
      // Enough for a quarter of the way, no longer for a third.
      await _pull(tester, from, 220);
      expect(pageTop(tester), 0);
      await tester.flingFrom(from, const Offset(0, 60), 1500);
      await tester.pumpAndSettle();
      expect(pageTop(tester), 0);
      await tester.timedDragFrom(
        from,
        const Offset(200, 250),
        const Duration(seconds: 2),
      );
      await tester.pumpAndSettle();
      expect(_page, findsOneWidget, reason: '$from');
      expect(pageTop(tester), 0);
    }
  });

  testWidgets('the page starts without a jump after the longer slop', (
    tester,
  ) async {
    await _open(tester);
    await _toTop(tester);
    final finger = await tester.startGesture(_card(tester));

    for (var i = 0; i < 12; i++) {
      await finger.moveBy(const Offset(0, 2.5));
      await tester.pump();
    }
    // 30 px: the page is still where it was.
    expect(pageTop(tester), 0);
    for (var i = 0; i < 8; i++) {
      await finger.moveBy(const Offset(0, 2.5));
      await tester.pump();
    }
    expect(pageTop(tester), inInclusiveRange(1, 20));
    await finger.up();
    await tester.pumpAndSettle();
  });

  testWidgets('a fling back up keeps the page', (tester) async {
    await _open(tester);

    final finger = await tester.startGesture(_header);
    await finger.moveBy(const Offset(0, 40));
    for (var i = 1; i <= 30; i++) {
      await finger.moveBy(
        const Offset(0, 10),
        timeStamp: Duration(milliseconds: 16 * i),
      );
    }
    for (var i = 31; i <= 36; i++) {
      await finger.moveBy(
        const Offset(0, -20),
        timeStamp: Duration(milliseconds: 16 * i),
      );
    }
    await finger.up(timeStamp: const Duration(milliseconds: 16 * 37));
    await tester.pumpAndSettle();

    expect(_page, findsOneWidget);
    expect(pageTop(tester), 0);
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('the list at its top pulls the page on ${platform.name}', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = platform;
      await _open(tester);
      await _toTop(tester);

      await _pull(tester, _card(tester), 300);
      debugDefaultTargetPlatformOverride = null;

      expect(_page, findsNothing);
    });
  }

  testWidgets('a pull below the top rolls the window and keeps the page', (
    tester,
  ) async {
    await _open(tester);

    await _pull(tester, tester.getCenter(find.text('Lateral raise')), 200);

    expect(pageTop(tester), 0);
    expect(_page, findsOneWidget);
  });

  testWidgets('pushing back up hands the finger to the window', (tester) async {
    final stores = await _open(tester);
    await _toTop(tester);

    final finger = await tester.startGesture(_card(tester));
    await finger.moveBy(const Offset(0, 40));
    await finger.moveBy(const Offset(0, 60));
    await tester.pump();
    expect(pageTop(tester), greaterThan(0));
    await finger.moveBy(const Offset(0, -150));
    await tester.pump();
    expect(pageTop(tester), 0);
    await finger.moveBy(
      const Offset(0, -150),
      timeStamp: const Duration(seconds: 1),
    );
    await finger.up();
    await tester.pumpAndSettle();

    expect(pageTop(tester), 0);
    // The window rolled on to the next exercise.
    final workout = stores.session.current!;
    expect(workout.currentExerciseId, workout.exercises[1].id);
  });

  testWidgets("a slow finger rolls the window with Android's short slop", (
    tester,
  ) async {
    final stores = await _open(tester);
    // Android starts a drag sooner than an iPhone.
    tester.view.gestureSettings = GestureSettings(
      physicalTouchSlop: 8 * tester.view.devicePixelRatio,
    );
    addTearDown(tester.view.resetGestureSettings);
    await tester.pump();
    await _toTop(tester);
    await tester.tap(find.bySemanticsLabel('Lateral raise'));
    await tester.pumpAndSettle();
    final second = _current(stores);
    expect(second, greaterThan(0));
    const window = Offset(200, 420);
    expect(MediaQuery.gestureSettingsOf(tester.element(_page)).touchSlop, 8);

    await _slide(tester, window, 200);
    expect(_current(stores), second - 1);
    expect(pageTop(tester), 0);

    await _slide(tester, window, -200);
    expect(_current(stores), second);
    expect(pageTop(tester), 0);

    // Up to the very top, one exercise for each pull.
    for (var at = second - 1; at >= 0; at--) {
      await _slide(tester, window, 200);
      expect(_current(stores), at);
    }
    await _slide(tester, _card(tester), 300);
    expect(_page, findsNothing);
  });

  testWidgets('a number field turns and leaves the page where it is', (
    tester,
  ) async {
    await _open(tester);
    await _toTop(tester);
    // The finished exercise at the top shows fields only for an opened set.
    await tester.tap(find.bySemanticsLabel('Edit set 1'));
    await tester.pumpAndSettle();

    await _pull(tester, tester.getCenter(find.bySemanticsLabel('Weight')), 200);

    expect(_page, findsOneWidget);
    expect(pageTop(tester), 0);
  });

  testWidgets('iOS cannot swipe it away from the side', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await _open(tester);

    await tester.dragFrom(const Offset(2, 400), const Offset(350, 0));
    await tester.pumpAndSettle();
    debugDefaultTargetPlatformOverride = null;

    expect(_page, findsOneWidget);
    expect(tester.getTopLeft(_page), Offset.zero);
  });

  testWidgets('the back gesture previews and then finishes the way down', (
    tester,
  ) async {
    await _open(tester);

    await backGesture(tester, 'startBackGesture', progress: 0);
    await backGesture(tester, 'updateBackGestureProgress', progress: 0.6);
    expect(pageTop(tester), greaterThan(0));
    expect(pageTop(tester), lessThan(200));

    await backGesture(tester, 'commitBackGesture');
    await tester.pumpAndSettle();
    expect(_page, findsNothing);
    expect(find.byType(ZRunningBar), findsOneWidget);
  });

  testWidgets('a cancelled back gesture returns the page', (tester) async {
    await _open(tester);

    await backGesture(tester, 'startBackGesture', progress: 0);
    await backGesture(tester, 'updateBackGestureProgress', progress: 0.6);
    await backGesture(tester, 'cancelBackGesture');
    await tester.pumpAndSettle();

    expect(pageTop(tester), 0);
    // And the page still answers.
    await tester.tap(find.bySemanticsLabel('Minimise workout'));
    await tester.pumpAndSettle();
    expect(_page, findsNothing);
  });

  testWidgets('the back button of Android is left to the navigator', (
    tester,
  ) async {
    await _open(tester);

    await backGesture(tester, 'startBackGesture', progress: 0, button: true);
    await backGesture(tester, 'commitBackGesture');
    await tester.pumpAndSettle();

    expect(_page, findsNothing);
  });

  testWidgets('with reduced motion it only fades', (tester) async {
    await pumpShell(tester, calm: true);

    await tester.tap(find.byType(ZRunningBar));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));

    expect(pageTop(tester), 0);
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('without a workout it leaves like other pages', (tester) async {
    final stores = standing();
    await pumpShell(tester, stores: stores);
    await openFromBar(tester);

    await stores.session.discard();
    Routes.home(tester.element(_page));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));

    expect(pageTop(tester), 0);
    expect(tester.getTopLeft(_page).dx, greaterThan(0));
    await tester.pumpAndSettle();
    expect(_page, findsNothing);
  });

  testWidgets('knows whether it is open, also below other pages', (
    tester,
  ) async {
    await pumpShell(tester);
    expect(RunningWorkoutRoute.isOpen, isFalse);

    await openFromBar(tester);
    unawaited(Routes.finishWorkout(tester.element(_page)));
    await tester.pumpAndSettle();
    expect(RunningWorkoutRoute.isOpen, isTrue);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keep training'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Minimise workout'));
    await tester.pumpAndSettle();
    expect(RunningWorkoutRoute.isOpen, isFalse);
  });

  testWidgets('without a bar it rises from where the bar would be', (
    tester,
  ) async {
    await pumpShell(tester, stores: standing());
    final top = tester.getTopLeft(find.byType(ZRunningBar)).dy;

    expect(RunningBarAnchor.rect!.top, top);
  });
}
