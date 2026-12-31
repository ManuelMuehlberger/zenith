import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/app_shell.dart';
import 'package:zenith/dev/sample_data.dart';
import 'package:zenith/dev/sample_session_store.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/stores.dart';
import 'package:zenith/features/finish/finish_page.dart';
import 'package:zenith/features/home/home_page.dart';
import 'package:zenith/features/home/workouts_card.dart';
import 'package:zenith/features/insights/insights_page.dart';
import 'package:zenith/features/running/running_workout_page.dart';
import 'package:zenith/features/workouts/carriable.dart';
import 'package:zenith/features/workouts/workouts_page.dart';
import 'package:zenith/ui/navigation.dart';
import 'package:zenith/ui/surfaces.dart';

import '../helpers/redesign_checks.dart';
import 'running_shell_harness.dart';

const _still = 'Still training?';

ScrollPosition _home(WidgetTester tester) => tester
    .state<ScrollableState>(
      find.descendant(
        of: find.byType(HomePage),
        matching: find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        ),
      ),
    )
    .position;

Future<void> _tab(WidgetTester tester, String name) async {
  await tester.tap(find.text(name).last);
  await tester.pumpAndSettle();
}

/// Holds a workout or folder until it is lifted.
Future<TestGesture> _lift(WidgetTester tester, RegExp label) async {
  final finger = await tester.startGesture(
    tester.getCenter(find.bySemanticsLabel(label).first),
  );
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pumpAndSettle();
  return finger;
}

/// Leaves the app and comes back.
Future<void> _reopen(WidgetTester tester) async {
  tester.binding
    ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
    ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  await tester.pumpAndSettle();
}

SampleStores _leftOpen(int minutes, {bool logged = true}) {
  final stores = standing();
  age(
    stores,
    startedBefore: const Duration(hours: 3),
    loggedBefore: logged ? Duration(minutes: minutes) : null,
  );
  return stores;
}

class _Health extends ChangeNotifier implements HealthStore {
  var syncs = 0;

  @override
  Future<void> sync() async => syncs++;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('the automatic backup hears when the app is left and opened', (
    tester,
  ) async {
    final stores = await pumpShell(tester);
    final backup = stores.sampleAutoBackup;
    expect(backup.isQuiet, isTrue);
    backup.moments.clear();
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    expect(backup.moments, ['appHidden']);
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    expect(backup.moments, ['appHidden', 'appShown']);
    await tester.pumpAndSettle();
  });

  testWidgets('a pull on the bar opens the running workout', (tester) async {
    await pumpShell(tester);

    await tester.fling(find.byType(ZRunningBar), const Offset(0, -80), 1500);
    await tester.pumpAndSettle();

    expect(find.byType(RunningWorkoutPage), findsOneWidget);
    expect(pageTop(tester), 0);
  });

  testWidgets('coming back reads the health app', (tester) async {
    final sample = SampleStores();
    final health = _Health();
    final stores = AppStores(
      profile: sample.profile,
      exercises: sample.exercises,
      plans: sample.plans,
      session: sample.session,
      history: sample.history,
      insights: sample.insights,
      backup: sample.backup,
      now: sample.now,
      health: health,
    );
    await pumpZ(tester, const AppShell(), stores: stores);
    expect(health.syncs, 0);

    await _reopen(tester);

    expect(health.syncs, 1);
  });

  testWidgets('the tabs switch pages', (tester) async {
    await pumpShell(tester, stores: SampleStores());

    expect(find.byType(HomePage), findsOneWidget);
    expect(find.byType(ZRunningBar), findsNothing);

    await _tab(tester, 'Workouts');
    expect(find.byType(WorkoutsPage), findsOneWidget);

    await _tab(tester, 'Insights');
    expect(find.byType(InsightsPage), findsOneWidget);
  });

  testWidgets('a running workout shows its bar, which opens it', (
    tester,
  ) async {
    await pumpShell(tester);

    expect(find.text('Set 2 of 3'), findsOneWidget);
    await openFromBar(tester);

    expect(find.byType(RunningWorkoutPage), findsOneWidget);
  });

  testWidgets('the page runs under the bar, beside its corners', (
    tester,
  ) async {
    await pumpShell(tester);
    final bar = tester.getRect(find.byType(ZRunningBar));

    expect(tester.getBottomLeft(find.byType(HomePage)).dy, bar.bottom);
    expect(tester.getTopLeft(find.byType(ZTabBar)).dy, bar.bottom);
  });

  testWidgets('the last card can be scrolled clear of the bar', (tester) async {
    await pumpShell(tester);

    _home(tester).jumpTo(_home(tester).maxScrollExtent);
    await tester.pumpAndSettle();

    expect(
      tester.getBottomLeft(find.byType(WorkoutsCard)).dy,
      moreOrLessEquals(
        tester.getTopLeft(find.byType(ZRunningBar)).dy - 16,
        epsilon: 0.5,
      ),
    );
  });

  testWidgets('a tab ends 16 above the tab bar without a workout', (
    tester,
  ) async {
    await pumpShell(tester, stores: SampleStores());

    _home(tester).jumpTo(_home(tester).maxScrollExtent);
    await tester.pumpAndSettle();

    expect(
      tester.getBottomLeft(find.byType(WorkoutsCard)).dy,
      moreOrLessEquals(
        tester.getTopLeft(find.byType(ZTabBar)).dy - 16,
        epsilon: 0.5,
      ),
    );
  });

  testWidgets('the opened calendar ends above the bar', (tester) async {
    await pumpShell(tester);
    final open = find.bySemanticsLabel(RegExp('Open the calendar'));
    await tester.ensureVisible(open);
    await tester.pumpAndSettle();
    await tester.tap(open);
    await tester.pumpAndSettle();

    expect(
      tester.getBottomLeft(find.byType(WorkoutsCard)).dy,
      lessThan(tester.getTopLeft(find.byType(ZRunningBar)).dy),
    );
  });

  testWidgets('without a workout the page ends at the tab bar', (tester) async {
    await pumpShell(tester, stores: SampleStores());

    expect(
      tester.getBottomLeft(find.byType(HomePage)).dy,
      tester.getTopLeft(find.byType(ZTabBar)).dy,
    );
  });

  testWidgets('a tab keeps its place, a second tap goes to the top', (
    tester,
  ) async {
    await pumpShell(tester);
    _home(tester).jumpTo(120);
    await tester.pumpAndSettle();

    await _tab(tester, 'Insights');
    await _tab(tester, 'Home');
    expect(_home(tester).pixels, 120);

    await _tab(tester, 'Home');
    expect(_home(tester).pixels, 0);
  });

  testWidgets('with reduced motion the top is there at once', (tester) async {
    await pumpShell(tester, calm: true);
    _home(tester).jumpTo(120);

    await tester.tap(find.text('Home').last);
    await tester.pump();

    expect(_home(tester).pixels, 0);
    expect(tester.hasRunningAnimations, isFalse);
  });

  for (final tab in ['Workouts', 'Insights']) {
    testWidgets('back from $tab leads to Home', (tester) async {
      await pumpShell(tester);
      await _tab(tester, tab);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(tester.widget<ZTabBar>(find.byType(ZTabBar)).selected, ZTab.home);
    });
  }

  testWidgets('back first closes what is open on the page', (tester) async {
    await pumpShell(tester);
    await _tab(tester, 'Insights');
    await tester.tap(find.bySemanticsLabel(RegExp('^Timeframe')));
    await tester.pumpAndSettle();
    ZTab selected() => tester.widget<ZTabBar>(find.byType(ZTabBar)).selected;

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(selected(), ZTab.insights);
    expect(find.text('4 weeks'), findsNothing);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(selected(), ZTab.home);
  });

  testWidgets('back puts down a workout that is carried', (tester) async {
    await pumpShell(tester);
    await _tab(tester, 'Workouts');
    final finger = await _lift(tester, RegExp('^Travel, '));
    ZTab selected() => tester.widget<ZTabBar>(find.byType(ZTabBar)).selected;
    expect(find.byType(CarriedCard), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(CarriedCard), findsNothing);
    expect(selected(), ZTab.workouts);
    await finger.up();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(selected(), ZTab.home);
  });

  testWidgets('the page follows above the bar of a running workout', (
    tester,
  ) async {
    await pumpShell(tester, size: const Size(390, 700));
    await _tab(tester, 'Workouts');
    final finger = await _lift(tester, RegExp('^Pull day'));
    final page = tester
        .state<ScrollableState>(
          find.descendant(
            of: find.byType(WorkoutsPage),
            matching: find.byType(Scrollable),
          ),
        )
        .position;
    expect(page.pixels, 0);
    final bar = tester.getTopLeft(find.byType(ZRunningBar));
    await finger.moveTo(bar + const Offset(200, -60));
    await tester.pump(const Duration(seconds: 1));
    expect(page.pixels, 0);
    await finger.moveTo(bar + const Offset(200, -10));
    for (var i = 0; i < 100; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(page.pixels, page.maxScrollExtent);
    await finger.cancel();
    await tester.pumpAndSettle();
  });

  testWidgets('a carried workout does not come along to another tab', (
    tester,
  ) async {
    await pumpShell(tester);
    await _tab(tester, 'Workouts');
    final finger = await _lift(tester, RegExp('^Travel, '));
    expect(find.byType(CarriedCard), findsOneWidget);

    await tester.tap(find.text('Insights').last, pointer: 9);
    await tester.pumpAndSettle();
    expect(find.byType(CarriedCard), findsNothing);
    await finger.moveBy(const Offset(0, 40));
    await finger.up();
    await _tab(tester, 'Workouts');
    expect(find.byType(CarriedCard), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('back from Home is left to the system', (tester) async {
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        calls.add(call.method);
        return null;
      },
    );
    await pumpShell(tester);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(calls, contains('SystemNavigator.pop'));
  });

  testWidgets('59 minutes after the last set the bar is simply there', (
    tester,
  ) async {
    await pumpShell(tester, stores: _leftOpen(59));

    expect(find.text(_still), findsNothing);
    expect(find.byType(ZRunningBar), findsOneWidget);
  });

  testWidgets('asks over the workout after 60 minutes, and keeps going', (
    tester,
  ) async {
    final stores = _leftOpen(60);
    await pumpShell(tester, stores: stores);
    expect(find.text(_still), findsOneWidget);
    expect(find.text('You logged the last set at 17:00.'), findsOneWidget);
    expect(find.byType(RunningWorkoutPage), findsOneWidget);
    await expectAccessibleTargets(tester);

    await tester.tap(find.text('Keep going'));
    await tester.pumpAndSettle();

    expect(find.text(_still), findsNothing);
    expect(find.byType(RunningWorkoutPage), findsOneWidget);
    expect(stores.session.quiet!.since, stores.now());
  });

  testWidgets('finishes with the minutes to the last set', (tester) async {
    final stores = _leftOpen(61);
    await pumpShell(tester, stores: stores);

    await tester.tap(find.text('Finish with 119 minutes'));
    await tester.pumpAndSettle();

    expect(find.byType(FinishPage), findsOneWidget);
    expect(find.text('119'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keep training'));
    await tester.pumpAndSettle();
    expect(find.byType(RunningWorkoutPage), findsOneWidget);
    expect(stores.session.current, isNotNull);
  });

  testWidgets('discards after asking once more', (tester) async {
    final stores = _leftOpen(61);
    await pumpShell(tester, stores: stores);

    await tester.tap(find.text('Discard workout'));
    await tester.pumpAndSettle();
    expect(find.text('Discard 5 logged sets?'), findsOneWidget);
    await tester.tap(find.text('Discard workout'));
    await tester.pumpAndSettle();

    expect(stores.session.current, isNull);
    expect(find.byType(RunningWorkoutPage), findsNothing);
  });

  testWidgets('asks once for each quiet time', (tester) async {
    final stores = _leftOpen(61);
    await pumpShell(tester, stores: stores);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text(_still), findsNothing);

    await _reopen(tester);

    expect(find.text(_still), findsNothing);
  });

  testWidgets('without a set there is nothing to finish', (tester) async {
    final stores = _leftOpen(0, logged: false);
    await pumpShell(tester, stores: stores);
    expect(find.text('Nothing logged yet.'), findsOneWidget);
    expect(find.textContaining('Finish with'), findsNothing);

    await tester.tap(find.text('Discard workout'));
    await tester.pumpAndSettle();

    expect(stores.session.current, isNull);
    expect(find.byType(RunningWorkoutPage), findsNothing);
  });

  testWidgets('asks when the app comes back, also above the workout', (
    tester,
  ) async {
    final stores = await pumpShell(tester);
    await openFromBar(tester);
    age(
      stores,
      startedBefore: const Duration(hours: 3),
      loggedBefore: const Duration(minutes: 61),
    );

    await _reopen(tester);

    expect(find.text(_still), findsOneWidget);
    expect(find.byType(RunningWorkoutPage), findsOneWidget);
  });

  testWidgets('does not ask on the finish page', (tester) async {
    final stores = await pumpShell(tester);
    stores.liveTarget!.value = LiveTarget.finish;
    await tester.pumpAndSettle();
    age(
      stores,
      startedBefore: const Duration(hours: 3),
      loggedBefore: const Duration(minutes: 61),
    );

    await _reopen(tester);

    expect(find.text(_still), findsNothing);
  });

  testWidgets('a workout that is loaded later is looked at too', (
    tester,
  ) async {
    final stores = SampleStores(now: () => DateTime(2026, 12, 22, 18));
    await pumpShell(tester, stores: stores);

    await stores.session.startEmpty();
    await tester.pumpAndSettle();

    // Just started: nothing to ask.
    expect(find.text(_still), findsNothing);
    expect(stores.session.current, isNotNull);
  });

  group('the live card', () {
    Future<void> open(
      WidgetTester tester,
      SampleStores stores,
      LiveTarget target,
    ) async {
      stores.liveTarget!.value = target;
      await tester.pumpAndSettle();
      expect(stores.liveTarget!.value, isNull);
    }

    testWidgets('opens the running workout, once', (tester) async {
      final stores = await pumpShell(tester);

      await open(tester, stores, LiveTarget.workout);
      await open(tester, stores, LiveTarget.workout);
      expect(find.byType(RunningWorkoutPage), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Minimise workout'));
      await tester.pumpAndSettle();
      expect(find.byType(RunningWorkoutPage), findsNothing);
    });

    testWidgets('that started the app leads there too', (tester) async {
      final stores = standing()..liveTarget!.value = LiveTarget.workout;

      await pumpShell(tester, stores: stores);

      expect(find.byType(RunningWorkoutPage), findsOneWidget);
      expect(stores.liveTarget!.value, isNull);
    });

    testWidgets('opens the finish page above the workout', (tester) async {
      final stores = await pumpShell(tester);

      await open(tester, stores, LiveTarget.finish);

      expect(find.byType(FinishPage), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Keep training'));
      await tester.pumpAndSettle();
      expect(find.byType(RunningWorkoutPage), findsOneWidget);
    });

    testWidgets('opens the list of exercises', (tester) async {
      final stores = await pumpShell(tester);

      await open(tester, stores, LiveTarget.addExercise);

      expect(find.text('Add exercises'), findsOneWidget);
    });

    testWidgets('asks over the workout when the last set is long ago', (
      tester,
    ) async {
      final stores = _leftOpen(61)..liveTarget!.value = LiveTarget.workout;

      await pumpShell(tester, stores: stores);

      expect(find.text(_still), findsOneWidget);
      expect(find.byType(RunningWorkoutPage), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(stores.liveTarget!.value, isNull);
    });

    testWidgets('of a workout that is gone leads nowhere', (tester) async {
      final stores = await pumpShell(tester, stores: SampleStores());

      await open(tester, stores, LiveTarget.workout);

      expect(find.byType(RunningWorkoutPage), findsNothing);
    });
  });

  testWidgets('decides nothing while sets from the live card are missing', (
    tester,
  ) async {
    for (final logged in [true, false]) {
      final stores = _leftOpen(61, logged: logged);
      final session = (stores.session as SampleSessionStore)
        ..whenCatchingUp = () => throw const SampleFailure();
      stores.liveTarget!.value = LiveTarget.workout;

      await pumpShell(tester, stores: stores);
      expect(find.text("Couldn't save the last sets"), findsOneWidget);
      expect(find.text(_still), findsNothing);
      expect(stores.session.current, isNotNull);
      expect(find.byType(RunningWorkoutPage), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));

      session.whenCatchingUp = null;
      await _reopen(tester);
      expect(find.text(_still), findsOneWidget);
      expect(stores.session.current, isNotNull);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('says when the answer cannot be saved', (tester) async {
    final stores = standing(SampleVariant.failing);
    age(
      stores,
      startedBefore: const Duration(hours: 3),
      loggedBefore: const Duration(minutes: 61),
    );
    await pumpShell(tester, stores: stores);

    await tester.tap(find.text('Keep going'));
    await tester.pumpAndSettle();

    expect(find.text("Couldn't keep the workout going"), findsOneWidget);
    expect(stores.session.current, isNotNull);
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('a note floats above the bars', (tester) async {
    await pumpShell(tester);

    showZNote(tester.element(find.byType(ZTabBar)), 'Saved');
    await tester.pumpAndSettle();

    expect(
      tester.getBottomLeft(find.text('Saved')).dy,
      lessThan(tester.getTopLeft(find.byType(ZRunningBar)).dy),
    );
    await tester.pump(const Duration(seconds: 4));
    expect(find.text('Saved'), findsNothing);
  });

  testWidgets('tap targets are large enough and labelled', (tester) async {
    await pumpShell(tester);

    await expectAccessibleTargets(tester);
  });

  testWidgets('large text fits', (tester) async {
    await expectFitsLargeText(tester, const AppShell(), stores: standing());
    await expectFitsLargeText(tester, const AppShell(), stores: _leftOpen(61));
  });
}
