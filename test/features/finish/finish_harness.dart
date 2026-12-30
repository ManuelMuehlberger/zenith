import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/routes.dart';
import 'package:zenith/dev/sample_session_store.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/history.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/features/finish/finish_page.dart';

import '../../helpers/redesign_checks.dart';

/// A clock that moves only when a test says so.
class TestClock {
  DateTime time = DateTime(2026, 12, 22, 18);
  DateTime call() => time;
}

/// The finish page opened over another page, by default for a Push day with 5
/// of 13 sets done that started 19 minutes ago.
class Finishing {
  Finishing._(this.tester, this.stores, this.haptics);
  final WidgetTester tester;
  final SampleStores stores;

  /// The kinds of every vibration so far.
  final List<String> haptics;

  static const _start = Key('start');

  /// With [settle] false the page has just been opened.
  static Future<Finishing> pump(
    WidgetTester tester, {
    SampleVariant variant = SampleVariant.running,
    Size size = const Size(390, 1400),
    double textScale = 1,
    bool calm = false,
    bool dark = false,
    bool settle = true,
    Future<void> Function(SampleStores stores)? prepare,
  }) async {
    final haptics = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          haptics.add('${call.arguments}');
        }
        return null;
      },
    );
    final stores = SampleStores(variant: variant, now: TestClock().call);
    await prepare?.call(stores);
    await pumpZ(
      tester,
      const SizedBox(key: _start),
      stores: stores,
      size: size,
      textScale: textScale,
      calm: calm,
      dark: dark,
    );
    final page = Finishing._(tester, stores, haptics);
    await page.open(settle: settle);
    return page;
  }

  Future<void> open({bool settle = true}) async {
    unawaited(Routes.finishWorkout(tester.element(find.byKey(_start))));
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
      await tester.pump();
    }
  }

  Future<void> back() async {
    // An open keyboard would be put away first.
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tap('Back');
    await tap('Keep training');
    expect(find.byType(FinishPage), findsNothing);
  }

  Future<void> tap(String label) async {
    final target = find.bySemanticsLabel(label).first;
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  /// Lets a note go away, whose timer would else outlive the test.
  Future<void> expireNotes() async {
    await tester.pump(const Duration(seconds: 6));
  }
}

/// A workout this morning, so that the running one is one more this week.
Future<void> Function(SampleStores) workoutsThisWeek(int count) =>
    (stores) async {
      final data = (stores.session as SampleSessionStore).data;
      final old = data.history.first;
      for (var i = 0; i < count; i++) {
        data.addWorkout(
          PastWorkout(
            id: 'extra-$i',
            name: old.name,
            style: old.style,
            color: old.color,
            startedAt: DateTime(2026, 12, 22, 7),
            minutes: old.minutes,
            exercises: old.exercises,
          ),
        );
      }
    };

/// Makes the first logged set of each named exercise heavier than ever.
Future<void> Function(SampleStores) heavier(Map<String, double> kg) =>
    (stores) async {
      for (final exercise in stores.session.current!.exercises) {
        final top = kg[exercise.exercise.name];
        if (top == null) continue;
        await stores.session.correctSet(
          exercise.id,
          exercise.sets.first.id,
          SetEntry.strength(reps: 8, kg: top),
        );
      }
    };

/// Pull-ups with 12.5 kg added, heavier than the 10 kg of a workout before.
Future<void> weightedPullUps(SampleStores stores) async {
  final data = (stores.session as SampleSessionStore).data;
  final pullUp = stores.exercises.all.firstWhere((e) => e.name == 'Pull-up');
  final old = data.history.first;
  data.addWorkout(
    PastWorkout(
      id: 'pulls',
      name: old.name,
      style: old.style,
      color: old.color,
      startedAt: DateTime(2026, 12, 2, 7),
      minutes: 30,
      exercises: [
        PastExercise(
          id: 'pulls-1',
          exercise: pullUp,
          sets: const [SetEntry.strength(reps: 8, kg: 10)],
        ),
      ],
    ),
  );
  await stores.session.addExercise(pullUp);
  await stores.session.logSet(
    stores.session.current!.exercises.last.id,
    const SetEntry.strength(reps: 8, kg: 12.5),
  );
}

/// A workout of nothing but ten minutes on the rowing machine.
Future<void> cardioOnly(SampleStores stores) async {
  await stores.session.startEmpty();
  await stores.session.addExercise(
    stores.exercises.all.firstWhere((e) => e.name == 'Rowing machine'),
  );
  await stores.session.logSet(
    stores.session.current!.exercises.single.id,
    const SetEntry.cardio(seconds: 600, level: 5),
  );
}
