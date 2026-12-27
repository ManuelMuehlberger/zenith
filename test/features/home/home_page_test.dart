import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_session_store.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/domain/session.dart';
import 'package:zenith/domain/stores.dart';
import 'package:zenith/features/achievements/achievements_page.dart';
import 'package:zenith/features/history/history_page.dart';
import 'package:zenith/features/history/past_workout_page.dart';
import 'package:zenith/features/home/deck_card.dart';
import 'package:zenith/features/home/home_page.dart';
import 'package:zenith/features/home/insight_tiles.dart';
import 'package:zenith/features/home/month_card.dart';
import 'package:zenith/features/home/workouts_card.dart';
import 'package:zenith/features/plan/plan_page.dart';
import 'package:zenith/features/profile/profile_page.dart';
import 'package:zenith/features/running/running_workout_page.dart';
import 'package:zenith/features/volume/volume_page.dart';
import 'package:zenith/ui/first_workout.dart';
import 'package:zenith/ui/surfaces.dart';

import '../../helpers/gold.dart';
import '../../helpers/redesign_checks.dart';
import 'home_harness.dart';

void main() {
  for (final variant in SampleVariant.values) {
    testWidgets('${variant.name}: accessible, fits large text, stands still', (
      tester,
    ) async {
      await pumpHome(tester, sample(variant));
      expect(tester.takeException(), isNull);
      await expectAccessibleTargets(tester);

      await pumpHome(
        tester,
        sample(variant),
        size: const Size(360, 2400),
        textScale: 2,
      );
      expect(tester.takeException(), isNull);

      await expectStillWhenCalm(
        tester,
        const HomePage(),
        stores: sample(variant),
      );
    });
  }

  testWidgets('each variant has its cards', (tester) async {
    await pumpHome(tester, sample(SampleVariant.empty));
    expect(find.byType(FirstWorkoutCard), findsOneWidget);
    expect(find.text('See ready-made workouts'), findsOneWidget);
    expect(find.byType(InsightTiles), findsNothing);
    expect(find.byType(MonthCard), findsOneWidget);

    await pumpHome(tester, sample(SampleVariant.firstDay));
    expect(find.byType(DeckCard), findsNWidgets(3));
    // Never done workouts list their exercises like all others.
    await tester.tap(find.bySemanticsLabel('Show the exercises').first);
    await tester.pumpAndSettle();
    expect(find.text('and 1 more, about 50 min'), findsWidgets);
    expect(find.byType(InsightTiles), findsNothing);
    expect(find.byType(MonthCard), findsOneWidget);

    await pumpHome(tester, sample(SampleVariant.firstWeek));
    expect(find.byType(InsightTiles), findsOneWidget);
    expect(find.byType(MonthCard), findsOneWidget);

    await pumpHome(tester, sample());
    expect(find.byType(InsightTiles), findsOneWidget);
    expect(find.byType(WorkoutsCard), findsOneWidget);
  });

  testWidgets('names of 1 and 30 letters and ten workouts', (tester) async {
    for (final name in ['A', 'Bartholomewmaximiliankonstanti']) {
      final stores = sample();
      await stores.profile.save(Profile(name: name));
      final base = stores.plans.plans.first;
      for (var i = 0; i < 10; i++) {
        await stores.plans.savePlan(
          renamed(base, 'A workout with a really long name $i', id: 'n$i'),
        );
      }
      await pumpHome(tester, stores, size: const Size(360, 2400), textScale: 2);

      expect(find.text('Hey, $name'), findsOneWidget);
      expect(find.byType(DeckCard).evaluate().length, greaterThan(9));
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('it ends as the page of a tab', (tester) async {
    await pumpHome(tester, sample());

    expect(tester.widget<ZPage>(find.byType(ZPage)).inTab, isTrue);
  });

  testWidgets('everything leads to its page', (tester) async {
    Future<void> opens(Finder target, Type page) async {
      await pumpHome(tester, sample());
      await tester.tap(target);
      await tester.pumpAndSettle();
      expect(find.byType(page), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    }

    await opens(find.bySemanticsLabel('Profile and settings'), ProfilePage);
    await opens(find.text('Chest and shoulders are rested'), PlanPage);
    await opens(find.text('Start workout').first, RunningWorkoutPage);
    await opens(find.bySemanticsLabel(RegExp('^Volume')), VolumePage);
    await opens(find.bySemanticsLabel(RegExp('^New medal')), AchievementsPage);
    await opens(
      find.bySemanticsLabel('Leg day, Yesterday, 56 min'),
      PastWorkoutPage,
    );

    await pumpHome(tester, sample());
    await tester.tap(find.bySemanticsLabel(RegExp('Open the calendar')));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('All workouts, 51'));
    await tester.pumpAndSettle();
    expect(find.byType(HistoryPage), findsOneWidget);
  });

  testWidgets('what was done today opens, and so does its week', (
    tester,
  ) async {
    Future<void> opens(int workouts, String button, Type page) async {
      final stores = sample();
      stores.data
        ..history.clear()
        ..history.addAll([
          for (var i = 0; i < workouts; i++)
            workoutAt(DateTime(2026, 12, 22, 17 - i), id: 'w$i'),
        ]);
      await pumpHome(tester, stores);
      await tester.tap(find.text(button));
      await tester.pumpAndSettle();
      expect(find.byType(page), findsOneWidget);
      await tester.pumpWidget(const SizedBox());

      await pumpHome(tester, stores);
      await tester.tap(find.byType(DeckCard).first, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.byType(page), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    }

    await opens(1, 'See workout', PastWorkoutPage);
    await opens(3, 'See the week', HistoryPage);
  });

  testWidgets('the empty workout starts, a running one continues', (
    tester,
  ) async {
    final stores = sample(SampleVariant.empty);
    await stores.session.startEmpty();
    await pumpHome(tester, stores);
    await tester.tap(find.text('Continue workout'));
    await tester.pumpAndSettle();
    expect(find.byType(RunningWorkoutPage), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    final other = sample(SampleVariant.firstDay);
    await pumpHome(tester, other);
    await tester.dragUntilVisible(
      find.text('Empty workout'),
      find.byType(SingleChildScrollView),
      const Offset(-300, 0),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Empty workout'));
    await tester.pumpAndSettle();
    expect(other.session.current?.exercises, isEmpty);
  });

  testWidgets('a workout started from a plan continues without a question', (
    tester,
  ) async {
    final stores = sample();
    await stores.session.start(stores.plans.plans.first);
    final open = stores.session.current;
    expect(open?.planId, isNotNull);
    await pumpHome(tester, stores);

    await tester.tap(find.text('Continue workout'));
    await tester.pumpAndSettle();

    expect(find.byType(RunningWorkoutPage), findsOneWidget);
    expect(stores.session.current?.planId, open?.planId);
  });

  testWidgets('a workout started from the second card shows at once', (
    tester,
  ) async {
    final stores = sample();
    await pumpHome(tester, stores);
    await tester.fling(
      find.byType(SingleChildScrollView),
      const Offset(-80, 0),
      800,
    );
    await tester.pumpAndSettle();
    final cards = find.byType(DeckCard);
    expect(tester.getTopLeft(cards.at(1)).dx, 34);

    await stores.session.start(stores.plans.plans.last);
    await tester.pumpAndSettle();

    expect(tester.getTopLeft(cards.first).dx, 12);
    expect(
      find.descendant(of: cards.first, matching: find.text('Continue workout')),
      findsOneWidget,
    );
  });

  testWidgets('it reads once per change, not for swiping or the calendar', (
    tester,
  ) async {
    final stores = sample();
    final insights = CountingInsights(stores.insights);
    await pumpHome(tester, withInsights(stores, insights));
    expect(insights.reads, 1);

    await tester.fling(
      find.byType(SingleChildScrollView),
      const Offset(-200, 0),
      900,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel(RegExp('Open the calendar')));
    await tester.pumpAndSettle();
    expect(insights.reads, 1);

    await stores.profile.save(const Profile(name: 'Kim'));
    await tester.pump();
    expect(find.text('Hey, Kim'), findsOneWidget);
    expect(insights.reads, 2);
  });

  testWidgets('a start that fails shows a note', (tester) async {
    final stores = sample();
    await pumpHome(
      tester,
      AppStores(
        profile: stores.profile,
        exercises: stores.exercises,
        plans: stores.plans,
        session: _BrokenSession(),
        history: stores.history,
        insights: stores.insights,
        backup: stores.backup,
        now: stores.now,
      ),
    );
    await tester.tap(find.text('Start workout').first);
    await tester.pumpAndSettle();

    expect(find.text("Couldn't start the workout"), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('the gold day is named in the open calendar once chosen', (
    tester,
  ) async {
    final stores = sample();
    fiftyWorkouts((stores.session as SampleSessionStore).data);
    await pumpHome(tester, stores);
    Future<void> tap(Pattern label) async {
      await tester.tap(find.bySemanticsLabel(label).first);
      await tester.pumpAndSettle();
    }

    await tap(RegExp('Open the calendar'));
    expect(find.bySemanticsLabel(RegExp('^All workouts')), findsOneWidget);
    await tap(RegExp(r'50 workouts$'));

    expect(find.text('50 workouts'), findsOneWidget);
    expect(find.text('Saturday 19 December'), findsOneWidget);
    await tap(RegExp('^November'));
    expect(find.text('50 workouts'), findsNothing);
  });

  Finder firstCard() => find.byType(DeckCard).first;

  Future<void> hold(WidgetTester tester) async {
    await tester.longPressAt(
      tester.getTopLeft(firstCard()) + const Offset(60, 130),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('holding a card of a workout edits it', (tester) async {
    await pumpHome(tester, sample());
    await hold(tester);
    expect(find.text('Delete workout'), findsOneWidget);
    await tester.tap(find.text('Edit workout'));
    await tester.pumpAndSettle();
    expect(find.byType(PlanPage), findsOneWidget);
  });

  testWidgets('holding a card of a workout deletes it, with Undo', (
    tester,
  ) async {
    final phone = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          phone.add('${call.arguments}');
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final stores = sample();
    await pumpHome(tester, stores);
    final plans = [for (final plan in stores.plans.plans) plan.id];
    final name = tester.widget<DeckCard>(firstCard()).workout.name;

    await hold(tester);
    expect(phone, ['HapticFeedbackType.mediumImpact']);
    await tester.tap(find.text('Delete workout'));
    await tester.pumpAndSettle();
    expect(stores.plans.plans.length, plans.length - 1);
    expect(find.text('$name deleted'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect([for (final plan in stores.plans.plans) plan.id], plans);
  });

  testWidgets('a screen reader can edit and delete it from the card', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final stores = sample();
    await pumpHome(tester, stores);
    final name = tester.widget<DeckCard>(firstCard()).workout.name;

    expect(
      tester.getSemantics(find.bySemanticsLabel(RegExp('^$name')).first),
      containsSemantics(
        customActions: const [
          CustomSemanticsAction(label: 'Edit workout'),
          CustomSemanticsAction(label: 'Delete workout'),
        ],
      ),
    );
    semantics.dispose();
  });

  testWidgets('holding a button of the card does only what it says', (
    tester,
  ) async {
    await pumpHome(tester, sample());
    await tester.longPress(find.text('Start workout').first);
    await tester.pumpAndSettle();
    expect(find.text('Delete workout'), findsNothing);
    expect(find.byType(RunningWorkoutPage), findsOneWidget);
  });

  testWidgets('a card of no plan has nothing to hold', (tester) async {
    final stores = sample(SampleVariant.running);
    await pumpHome(tester, stores);
    await hold(tester);
    expect(find.text('Delete workout'), findsNothing);
  });
}

/// No workout runs and none can be started.
class _BrokenSession implements SessionStore {
  @override
  RunningWorkout? get current => null;
  @override
  void addListener(VoidCallback listener) {}
  @override
  void removeListener(VoidCallback listener) {}
  @override
  Future<void> start(WorkoutPlan plan) async => throw const SampleFailure();
  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
