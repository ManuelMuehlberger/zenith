import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/running_route.dart';
import 'package:zenith/features/running/keep_awake.dart';
import 'package:zenith/features/running/running_workout_page.dart';
import 'package:zenith/ui/navigation.dart';

import '../helpers/redesign_checks.dart';
import 'running_shell_harness.dart';

final Finder _page = find.byType(RunningWorkoutPage);
final Finder _bar = find.byType(ZRunningBar);

NavigatorState _navigator(WidgetTester tester) =>
    tester.state<NavigatorState>(find.byType(Navigator).first);

/// The page is the one of a route, not the picture of a pull.
bool _opened(WidgetTester tester) =>
    _page.evaluate().length == 1 &&
    ModalRoute.of(tester.element(_page)) is RunningWorkoutRoute;

/// Exactly one page lies over the tabs.
Future<void> _expectOnePage(WidgetTester tester) async {
  expect(_opened(tester), isTrue);
  _navigator(tester).pop();
  await tester.pumpAndSettle();
  expect(_navigator(tester).canPop(), isFalse);
}

/// Puts a finger on the bar and moves it [up] pixels without letting go.
Future<TestGesture> _pull(WidgetTester tester, double up) async {
  final finger = await tester.startGesture(tester.getCenter(_bar));
  await tester.pump();
  await finger.moveBy(
    Offset(0, -up),
    timeStamp: const Duration(milliseconds: 500),
  );
  await tester.pump();
  return finger;
}

/// Pulls slowly and lets go.
Future<void> _pullAndLetGo(WidgetTester tester, double up) async {
  await tester.timedDrag(_bar, Offset(0, -up), const Duration(seconds: 2));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the page follows the finger from the first pixels', (
    tester,
  ) async {
    await pumpShell(tester);
    final rest = tester.getTopLeft(_bar).dy;

    final finger = await tester.startGesture(tester.getCenter(_bar));
    await tester.pump();
    await finger.moveBy(const Offset(0, -20));
    await tester.pump();
    final first = pageTop(tester);
    await finger.moveBy(const Offset(0, -100));
    await tester.pump();

    // Without a status bar the page's top is the finger's way from the bar.
    expect(first, moreOrLessEquals(rest - 20, epsilon: 1));
    expect(pageTop(tester), moreOrLessEquals(rest - 120, epsilon: 1));
    expect(_opened(tester), isFalse);
    await finger.cancel();
    await tester.pumpAndSettle();
  });

  testWidgets('is built when the finger touches the bar', (tester) async {
    await pumpShell(tester);
    expect(_page, findsNothing);

    final finger = await tester.startGesture(tester.getCenter(_bar));
    await tester.pump();

    expect(_page, findsOneWidget);
    await finger.cancel();
    await tester.pumpAndSettle();
    expect(_page, findsNothing);
  });

  testWidgets('the screen may sleep until the page is opened', (tester) async {
    await pumpShell(tester);
    final asleep = find.ancestor(
      of: find.byType(KeepAwake),
      matching: find.byType(AllowSleep),
    );

    final finger = await _pull(tester, 300);
    expect(asleep, findsOneWidget);
    final state = tester.state(_page);
    await finger.up(timeStamp: const Duration(seconds: 1));
    await tester.pumpAndSettle();

    expect(asleep, findsNothing);
    // The page that was built for the pull is the one that was opened.
    expect(tester.state(_page), same(state));
  });

  testWidgets('a held bar stays in place and a pull takes the shade off', (
    tester,
  ) async {
    await pumpShell(tester);
    double shade() => tester
        .widget<AnimatedOpacity>(
          find.descendant(of: _bar, matching: find.byType(AnimatedOpacity)),
        )
        .opacity;
    final place = tester.getRect(_bar);

    final finger = await tester.startGesture(place.center);
    await tester.pump(const Duration(milliseconds: 250));

    expect(shade(), 1);
    expect(tester.getRect(_bar), place);

    await finger.moveBy(const Offset(0, -30));
    await tester.pump();

    expect(shade(), 0);
    await finger.cancel();
    await tester.pumpAndSettle();
    expect(shade(), 0);
  });

  testWidgets('a pull of a quarter of the way opens it', (tester) async {
    await pumpShell(tester);

    await _pullAndLetGo(tester, 250);

    expect(pageTop(tester), 0);
    await _expectOnePage(tester);
  });

  testWidgets('a short pull falls back and leaves nothing', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpShell(tester);

    await _pullAndLetGo(tester, 100);

    expect(_page, findsNothing);
    expect(find.bySemanticsLabel('Minimise workout'), findsNothing);
    expect(_navigator(tester).canPop(), isFalse);
    semantics.dispose();
  });

  testWidgets('a flick up opens it', (tester) async {
    await pumpShell(tester);

    await tester.fling(_bar, const Offset(0, -80), 1500);
    await tester.pumpAndSettle();

    expect(_opened(tester), isTrue);
  });

  testWidgets('a flick back down falls back', (tester) async {
    await pumpShell(tester);

    final finger = await tester.startGesture(tester.getCenter(_bar));
    var time = 0;
    Future<void> move(double dy) => finger.moveBy(
      Offset(0, dy),
      timeStamp: Duration(milliseconds: time += 16),
    );
    for (var i = 0; i < 30; i++) {
      await move(-10);
    }
    for (var i = 0; i < 6; i++) {
      await move(20);
    }
    await finger.up(timeStamp: Duration(milliseconds: time + 16));
    await tester.pumpAndSettle();

    expect(_page, findsNothing);
  });

  testWidgets('a cancelled pull falls back, however far it was', (
    tester,
  ) async {
    await pumpShell(tester);

    final finger = await _pull(tester, 500);
    await finger.cancel();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    expect(pageTop(tester), greaterThan(0));
    await tester.pumpAndSettle();

    expect(_page, findsNothing);
  });

  testWidgets('a finger catches the page that falls back', (tester) async {
    await pumpShell(tester);
    final finger = await _pull(tester, 150);
    await tester.pump(const Duration(seconds: 1));
    await finger.up(timeStamp: const Duration(seconds: 1));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    final caught = pageTop(tester);

    final again = await _pull(tester, 200);

    expect(pageTop(tester), moreOrLessEquals(caught - 200, epsilon: 2));
    await again.up(timeStamp: const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(_opened(tester), isTrue);
  });

  testWidgets('a finger catches the page that goes down', (tester) async {
    await pumpShell(tester);
    await openFromBar(tester);
    await tester.tap(find.bySemanticsLabel('Minimise workout'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    final caught = pageTop(tester);

    final finger = await _pull(tester, 100);

    expect(_page, findsOneWidget);
    expect(pageTop(tester), moreOrLessEquals(caught - 100, epsilon: 2));
    await finger.up(timeStamp: const Duration(seconds: 1));
    await tester.pumpAndSettle();
    await _expectOnePage(tester);
  });

  testWidgets('after a pull down the bar can be pulled up at once', (
    tester,
  ) async {
    await pumpShell(tester);
    await openFromBar(tester);
    await tester.flingFrom(const Offset(120, 30), const Offset(0, 300), 1500);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));

    await tester.fling(_bar, const Offset(0, -80), 1500);
    await tester.pumpAndSettle();

    await _expectOnePage(tester);
  });

  testWidgets('two quick pulls open one page', (tester) async {
    await pumpShell(tester);
    final at = tester.getCenter(_bar);

    await tester.flingFrom(at, const Offset(0, -80), 1500);
    await tester.flingFrom(at, const Offset(0, -80), 1500);
    await tester.pumpAndSettle();

    await _expectOnePage(tester);
  });

  testWidgets('two quick taps open one page', (tester) async {
    await pumpShell(tester);
    final at = tester.getCenter(_bar);

    await tester.tapAt(at);
    await tester.tapAt(at);
    await tester.pumpAndSettle();

    await _expectOnePage(tester);
  });

  testWidgets('the page behind does not scroll', (tester) async {
    await pumpShell(tester, size: const Size(390, 640));
    ScrollPosition behind() =>
        tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    expect(behind().maxScrollExtent, greaterThan(0));

    final finger = await _pull(tester, 120);

    expect(behind().pixels, 0);
    await finger.cancel();
    await tester.pumpAndSettle();
    expect(behind().pixels, 0);
  });

  testWidgets('a running rest stays as it was', (tester) async {
    final stores = await pumpShell(tester);
    final rest = stores.session.rest;
    expect(rest, isNotNull);

    await _pullAndLetGo(tester, 100);

    expect(stores.session.rest, rest);
  });

  testWidgets('the back gesture still leaves the app after a pull', (
    tester,
  ) async {
    await pumpShell(tester);
    await _pullAndLetGo(tester, 100);

    expect(await tester.binding.handlePopRoute(), isFalse);
  });

  testWidgets('with reduced motion a swipe up opens it with a fade', (
    tester,
  ) async {
    await pumpShell(tester, calm: true);

    final finger = await _pull(tester, 120);
    expect(_page, findsNothing);
    await finger.up(timeStamp: const Duration(seconds: 1));
    await tester.pumpAndSettle();

    expect(_page, findsNothing, reason: 'below the threshold');

    await tester.fling(_bar, const Offset(0, -80), 1500);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    expect(pageTop(tester), 0);
    await tester.pumpAndSettle();
    expect(_opened(tester), isTrue);
  });

  testWidgets('screen readers only get the tap', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpShell(tester);

    expect(
      tester.getSemantics(find.bySemanticsLabel(RegExp('^Back to'))),
      isSemantics(isButton: true, hasTapAction: true),
    );
    expect(tester, meetsGuideline(iOSTapTargetGuideline));
    semantics.dispose();
  });
}
