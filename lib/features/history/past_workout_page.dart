import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/routes.dart';
import '../../app/start_workout.dart';
import '../../domain/profile.dart';
import '../../domain/stores.dart';
import '../../ui/amounts.dart';
import '../../ui/awards.dart';
import '../../ui/controls.dart';
import '../../ui/icons.dart';
import '../../ui/progress_card.dart';
import '../../ui/surfaces.dart';
import 'mood_sheet.dart';
import 'past_exercises_card.dart';
import 'past_header_card.dart';
import 'past_mood_card.dart';
import 'past_workout_controller.dart';
import 'sets_sheet.dart';
import 'workout_menu_sheet.dart';

/// One done workout: results, changes, mood and note. It can be corrected,
/// repeated and deleted.
class PastWorkoutPage extends StatefulWidget {
  const PastWorkoutPage({required this.id, super.key});
  final String id;

  @override
  State<PastWorkoutPage> createState() => _PastWorkoutPageState();
}

class _PastWorkoutPageState extends State<PastWorkoutPage> {
  PastWorkoutController? _controller;
  var _starting = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller != null) return;
    final stores = AppScope.of(context);
    _controller = PastWorkoutController(
      history: stores.history,
      insights: stores.insights,
      id: widget.id,
      onWriteFailed: () => _note("Couldn't save the workout"),
    );
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  void _note(String text) {
    if (mounted) showZNote(context, text);
  }

  Future<void> _repeat() async {
    if (_starting) return;
    _starting = true;
    final controller = _controller!;
    await controller.flush();
    try {
      if (mounted) await startWorkout(context, repeat: controller.workout);
    } catch (_) {
      _note("Couldn't start the workout");
    }
    _starting = false;
  }

  Future<void> _changeMinutes() async {
    final controller = _controller!;
    final minutes = await showWorkoutTimeSheet(
      context,
      controller.workout!.minutes,
    );
    if (minutes != null) unawaited(controller.saveMinutes(minutes));
  }

  /// Deletes, leaves the page and offers Undo where the user lands.
  Future<void> _delete() async {
    final controller = _controller!;
    final name = controller.workout!.name;
    final navigator = Navigator.of(context);
    final Undo undo;
    try {
      undo = await controller.delete();
    } catch (_) {
      _note("Couldn't delete the workout");
      return;
    }
    if (!mounted) return;
    showZNote(
      context,
      '$name deleted',
      onUndo: () => unawaited(_takeBack(undo, navigator)),
    );
    navigator.pop();
  }

  /// The page is closed by then, so a failure is shown through [navigator].
  static Future<void> _takeBack(Undo undo, NavigatorState navigator) async {
    try {
      await undo();
    } catch (_) {
      if (navigator.mounted) _noteOn(navigator.overlay!, "Couldn't undo");
    }
  }

  /// A note needs a context inside the overlay.
  static void _noteOn(OverlayState overlay, String text) {
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (context) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (context.mounted) showZNote(context, text);
          entry
            ..remove()
            ..dispose();
        });
        return const SizedBox.shrink();
      },
    );
    overlay.insert(entry);
  }

  @override
  Widget build(BuildContext context) {
    final stores = AppScope.of(context);
    final controller = _controller!;
    return ListenableBuilder(
      listenable: Listenable.merge([
        controller,
        stores.profile,
        stores.insights,
      ]),
      builder: (context, _) {
        final workout = controller.workout;
        if (workout == null) {
          return const ZPage(header: ZHeader(), children: []);
        }
        final today = stores.now();
        final unit = stores.profile.profile?.unit ?? WeightUnit.kg;
        final reached = controller.summary?.milestones;
        final planId = workout.planId;
        final progress = planId == null
            ? null
            : stores.insights.workoutProgress(planId);
        return ZPage(
          header: ZHeader(
            trailing: ZIconButton(
              ZIcon.moreHorizontal,
              label: 'More',
              filled: true,
              onPressed: () => showWorkoutMenu(
                context,
                name: workout.name,
                onDelete: () => unawaited(_delete()),
              ),
            ),
          ),
          bottom: ZButton(
            'Repeat workout',
            onPressed: () => unawaited(_repeat()),
          ),
          children: [
            PastHeaderCard(
              workout,
              today: today,
              unit: unit,
              onEditMinutes: () => unawaited(_changeMinutes()),
            ),
            if (progress != null && progress.times.length >= 2)
              ZProgressCard(
                progress,
                today: today,
                workoutId: workout.id,
                onTap: () => unawaited(
                  Routes.workoutProgress(
                    context,
                    progress.planId,
                    workoutId: workout.id,
                  ),
                ),
              ),
            PastExercisesCard(
              workout,
              summary: controller.summary,
              medals: reached == null
                  ? const []
                  : AchievementData.reachedBy(stores, reached),
              onMedal: (award) => showMedalSheet(context, award),
              today: today,
              unit: unit,
              onCorrect: (id) => showSetsSheet(
                context,
                controller,
                pastExerciseId: id,
                unit: unit,
                dumbbells: stores.profile.profile?.dumbbells,
                highestLevel:
                    stores.profile.profile?.highestLevel ?? usualHighestLevel,
              ),
            ),
            PastMoodCard(
              mood: workout.mood,
              note: workout.note,
              onTap: () => showMoodSheet(context, controller),
            ),
          ],
        );
      },
    );
  }
}
