import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/stores.dart';

/// Gives the bench press of Push day a warm-up and a wind-down.
Future<void> addKinds(AppStores stores) async {
  final plan = stores.plans.plans.firstWhere((plan) => plan.id == 'push-day');
  final bench = plan.exercises.first;
  await stores.plans.savePlan(
    WorkoutPlan(
      id: plan.id,
      name: plan.name,
      style: plan.style,
      color: plan.color,
      folderId: plan.folderId,
      exercises: [
        PlannedExercise(
          id: bench.id,
          exercise: bench.exercise,
          restSeconds: bench.restSeconds,
          sets: [
            const SetEntry.strength(reps: 10, kg: 40, kind: SetKind.warmUp),
            ...bench.sets,
            const SetEntry.strength(reps: 15, kg: 50, kind: SetKind.windDown),
          ],
        ),
        ...plan.exercises.skip(1),
      ],
    ),
  );
}

/// One picture of the new app.
class Scene {
  const Scene(
    this.name, {
    this.page,
    this.variant = SampleVariant.full,
    this.act,
    this.grows = true,
    this.width = 390,
    this.still = false,
  });

  /// The name of the reference picture, for example `home--calendar`.
  final String name;

  /// The page to show. Null shows the app with its tabs.
  final Widget Function()? page;

  final SampleVariant variant;

  /// Brings the page into the state of the picture, for example by tapping.
  final Future<void> Function(WidgetTester tester)? act;

  /// False keeps the picture as high as the phone, for a page with a list that
  /// scrolls inside and would never be shown to its end.
  final bool grows;

  /// The width of the phone.
  final double width;

  /// Takes the picture as [act] left it, in the middle of an animation.
  final bool still;
}
