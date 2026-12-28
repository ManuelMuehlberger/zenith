import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_library_stores.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/history.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/features/history/past_workout_page.dart';
import 'package:zenith/features/progress/progress_hero.dart';
import 'package:zenith/features/progress/progress_rows.dart';
import 'package:zenith/features/progress/workout_progress_page.dart';
import 'package:zenith/features/exercises/exercise_info_page.dart';

import '../../helpers/gold.dart';
import '../../helpers/progress_fixtures.dart';
import '../../helpers/redesign_checks.dart';

SampleStores _stores([List<PastWorkout>? history]) {
  final stores = SampleStores(now: () => DateTime(2026, 12, 22, 18));
  if (history != null) {
    final data = (stores.history as SampleHistoryStore).data;
    data.history.clear();
    history.forEach(data.addWorkout);
  }
  return stores;
}

Future<void> _pump(
  WidgetTester tester, {
  SampleStores? stores,
  String plan = 'mixed',
  String? workoutId,
  Size size = referenceSize,
  double textScale = 1,
}) async {
  await pumpZ(
    tester,
    WorkoutProgressPage(planId: plan, workoutId: workoutId),
    stores: stores ?? _stores(),
    size: size,
    textScale: textScale,
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Pattern label) async {
  await tester.tap(find.bySemanticsLabel(label).first);
  await tester.pumpAndSettle();
}

/// The value a screen reader gets from the chart named [label].
String _valueOf(WidgetTester tester, String label) =>
    tester.getSemantics(find.bySemanticsLabel(label)).value;

/// Taps a chart at a share of its width.
Future<void> _at(WidgetTester tester, String label, double share) async {
  final box = tester.getRect(find.bySemanticsLabel(label));
  await tester.tapAt(Offset(box.left + box.width * share, box.center.dy));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a long break folds between workouts', (tester) async {
    await _pump(
      tester,
      stores: _stores([
        timeOf(DateTime(2025), {
          bench: lifted(40, [8]),
        }),
        ...weekly(3),
      ]),
    );
    expect(tester.widget<ProgressHero>(find.byType(ProgressHero)).axis.folds, {
      0,
    });
  });

  testWidgets('opens on the latest time with a row for each exercise', (
    tester,
  ) async {
    await _pump(tester, plan: 'push-day');

    expect(find.text('Push day'), findsOneWidget);
    expect(find.textContaining('Wed 16 Dec'), findsOneWidget);
    expect(find.text('19 Aug'), findsOneWidget);
    for (final name in ['Bench press', 'Overhead press', 'Lateral raise']) {
      expect(find.text(name), findsOneWidget);
    }
    expect(find.bySemanticsLabel('Earlier times'), findsNothing);
  });

  testWidgets('opens on the given time', (tester) async {
    await _pump(tester, stores: _stores(weekly(5)), workoutId: 't1');

    expect(_valueOf(tester, 'Every time'), startsWith('Wed 25 Nov'));
  });

  testWidgets('a tap on the bars or a line picks a time everywhere', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, stores: _stores(weekly(5)));

    await _at(tester, 'Every time', 0.02);
    expect(find.textContaining('Wed 18 Nov,'), findsOneWidget);
    expect(_valueOf(tester, 'Bench press'), contains('40 kg × 8, First time'));

    await _at(tester, 'Bench press', 0.5);
    expect(find.textContaining('Wed 2 Dec,'), findsOneWidget);
    expect(_valueOf(tester, 'Every time'), startsWith('Wed 2 Dec'));
    semantics.dispose();
  });

  testWidgets('dragging over a line picks the times it passes', (tester) async {
    await _pump(tester, stores: _stores(weekly(5)));
    final box = tester.getRect(find.bySemanticsLabel('Bench press'));

    await tester.dragFrom(
      Offset(box.right - 8, box.center.dy),
      Offset(-box.width + 16, 0),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Wed 18 Nov,'), findsOneWidget);
  });

  testWidgets('screen readers step through the times', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, stores: _stores(weekly(5)));
    final bars = tester.getSemantics(find.bySemanticsLabel('Every time'));

    bars.owner!.performAction(bars.id, SemanticsAction.decrease);
    await tester.pumpAndSettle();
    expect(find.textContaining('Wed 9 Dec,'), findsOneWidget);

    semantics.dispose();
  });

  testWidgets('of many times shows forty and moves through them', (
    tester,
  ) async {
    await _pump(tester, stores: _stores(weekly(90)));

    expect(find.text('18 Mar'), findsOneWidget);
    await _tap(tester, 'Earlier times');
    expect(find.text('18 Mar'), findsNothing);
    expect(find.textContaining('Wed 11 Mar,'), findsOneWidget);

    await _tap(tester, 'Later times');
    expect(find.textContaining('Wed 16 Dec,'), findsOneWidget);
    await expectAccessibleTargets(tester);
  });

  testWidgets('opens the chosen workout and the exercise of a row', (
    tester,
  ) async {
    await _pump(tester, plan: 'push-day');

    await _tap(tester, 'Open this workout');
    expect(find.byType(PastWorkoutPage), findsOneWidget);
    await _tap(tester, 'Back');

    await _tap(tester, 'Progress of Bench press');
    expect(find.byType(ExerciseInfoPage), findsOneWidget);
  });

  testWidgets('follows a change of the unit and a deleted time', (
    tester,
  ) async {
    final stores = _stores(weekly(3));
    await _pump(tester, stores: stores);

    await stores.profile.save(const Profile(name: 'Alex', unit: WeightUnit.lb));
    await tester.pumpAndSettle();
    expect(find.textContaining(' lb'), findsWidgets);

    await stores.history.delete('t2');
    await tester.pumpAndSettle();
    expect(find.textContaining('Wed 9 Dec,'), findsOneWidget);
  });

  testWidgets('has only its header without any time', (tester) async {
    await _pump(tester, plan: 'nothing');

    expect(find.byType(ProgressHero), findsNothing);
    expect(find.byType(ProgressRows), findsNothing);
  });

  testWidgets('large text fits, on a narrow phone too', (tester) async {
    for (final (size, scale) in [
      (const Size(360, 780), 2.0),
      (const Size(320, 700), 2.0),
      (const Size(320, 700), 1.0),
    ]) {
      await _pump(
        tester,
        stores: _stores(weekly(50)),
        size: size,
        textScale: scale,
      );
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('the 50th time is labelled until another is chosen', (
    tester,
  ) async {
    final stores = SampleStores(now: () => DateTime(2026, 12, 22, 18));
    pushDayTimes((stores.history as SampleHistoryStore).data, 50);
    await _pump(tester, stores: stores, plan: 'push-day');

    expect(find.text('50th time'), findsOneWidget);
    await _at(tester, 'Every time', 0.5);
    expect(find.text('50th time'), findsNothing);
  });

  testWidgets('a pause in lifting keeps every time without weight', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, stores: _stores(benchPause()));
    expect(find.textContaining('Wed 16 Dec, 52'), findsOneWidget);

    final bars = tester.getSemantics(find.bySemanticsLabel('Every time'));
    for (var i = 0; i < 4; i++) {
      bars.owner!.performAction(bars.id, SemanticsAction.decrease);
      await tester.pumpAndSettle();
    }

    expect(find.text('25 min'), findsOneWidget);
    expect(find.text('Wed 18 Nov, without weights'), findsOneWidget);
    expect(
      _valueOf(tester, 'Every time'),
      'Wed 18 Nov, 25 min, without weights',
    );
    semantics.dispose();
  });

  testWidgets('a few times without weight are no pause', (tester) async {
    await _pump(
      tester,
      stores: _stores([
        for (var i = 0; i < 4; i++)
          timeOf(DateTime(2026, 12, 16 - (3 - i) * 7, 17), {
            if (i != 2) bench: lifted(40, const [8]),
            rower: rowed(600),
          }, id: 't$i'),
      ]),
      workoutId: 't2',
    );

    expect(find.textContaining('without weights'), findsNothing);
    expect(find.text('1 set'), findsOneWidget);
  });
}
