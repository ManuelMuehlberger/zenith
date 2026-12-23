import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app/app_scope.dart';
import '../app/routes.dart';
import '../domain/muscle.dart';
import '../features/first_start/first_start_page.dart';
import '../ui/controls.dart';
import '../ui/surfaces.dart';
import 'gallery.dart';
import 'sample_stores.dart';

/// Switches the sample data and opens every page and the gallery.
// policy: allow-public-api part of the sample app.
class DebugPage extends StatelessWidget {
  const DebugPage({required this.variant, required this.onVariant, super.key});
  final SampleVariant variant;
  final ValueChanged<SampleVariant> onVariant;

  Map<String, VoidCallback> _pages(BuildContext context) {
    final stores = AppScope.of(context);
    final plan = stores.plans.plans.firstOrNull?.id;
    final exercise = stores.exercises.all.first.id;
    final workout = stores.history.workouts.firstOrNull?.id;

    void open(Future<Object?> page) => unawaited(page);
    void show(Widget page) => open(
      Navigator.of(
        context,
      ).push<void>(MaterialPageRoute<void>(builder: (_) => page)),
    );

    return {
      'Gallery': () => show(const GalleryPage()),
      'Running workout': () => open(Routes.runningWorkout(context)),
      'Finish': () => open(Routes.finishWorkout(context)),
      'Workout page': () => open(Routes.plan(context, plan)),
      'Exercise picker': () => open(Routes.pickExercises(context)),
      'Exercise library': () => open(Routes.exerciseLibrary(context)),
      'Exercise info': () => open(Routes.exerciseInfo(context, exercise)),
      'Own exercise': () => open(Routes.ownExercise(context)),
      'Strength': () => open(Routes.strength(context, muscle: Muscle.chest)),
      'Exercise progress': () =>
          open(Routes.exerciseProgress(context, exercise)),
      'Volume': () => open(Routes.volume(context)),
      'Body weight': () => open(Routes.bodyWeight(context)),
      'History': () => open(Routes.history(context)),
      'Workout time': () => open(Routes.workoutTime(context)),
      if (workout != null)
        'Past workout': () => open(Routes.pastWorkout(context, workout)),
      'Profile': () => open(Routes.profile(context)),
      'First start': () => show(const FirstStartPage()),
      'Achievements': () => open(Routes.achievements(context)),
    };
  }

  @override
  Widget build(BuildContext context) => ZPage(
    header: const ZHeader(title: 'Debug'),
    children: [
      const ZSectionTitle('Sample data'),
      ZCard(
        child: Column(
          children: [
            for (final value in SampleVariant.values)
              ZRow(
                title: value.name,
                trailing: ZRadio(selected: value == variant),
                onTap: () => onVariant(value),
              ),
          ],
        ),
      ),
      const ZSectionTitle('Pages'),
      ZCard(
        child: Column(
          children: [
            for (final MapEntry(key: name, value: open) in _pages(
              context,
            ).entries)
              ZRow(title: name, arrow: true, onTap: open),
          ],
        ),
      ),
    ],
  );
}
