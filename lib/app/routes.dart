import 'package:material_ui/material_ui.dart';

import '../domain/muscle.dart';
import '../features/achievements/achievements_page.dart';
import '../features/achievements/all_medals_page.dart';
import '../features/body_weight/body_weight_page.dart';
import '../features/exercises/exercise_info_page.dart';
import '../features/exercises/exercise_library_page.dart';
import '../features/exercises/exercise_picker_page.dart';
import '../features/finish/finish_page.dart';
import '../features/history/history_page.dart';
import '../features/history/past_workout_page.dart';
import '../features/history/workout_time_page.dart';
import '../features/mood/mood_page.dart';
import '../features/own_exercise/own_exercise_page.dart';
import '../features/plan/plan_page.dart';
import '../features/profile/auto_backup_page.dart';
import '../features/profile/plates_page.dart';
import '../features/profile/profile_page.dart';
import '../features/progress/workout_progress_page.dart';
import '../features/running/running_workout_page.dart';
import '../features/strength/strength_page.dart';
import '../features/volume/volume_page.dart';
import '../features/weight_lifted/weight_lifted_page.dart';
import '../theme/zenith_tokens.dart';
import '../ui/awards.dart';
import '../ui/card_flight.dart';
import '../ui/navigation.dart';
import 'app_scope.dart';
import 'app_state.dart';
import 'card_route.dart';
import 'running_route.dart';

/// The only way to open a page. A feature never imports another feature.
abstract final class Routes {
  /// Comes up out of the running bar. With [toTabs] the pages between it and
  /// the tabs are closed, so that minimising leads to the bar. A pull on the
  /// bar hands over the page it built, by [pageKey], and how far up it is.
  static Future<void> runningWorkout(
    BuildContext context, {
    bool toTabs = false,
    Key? pageKey,
    double from = 0,
  }) => Navigator.of(context).pushAndRemoveUntil(
    RunningWorkoutRoute(
      session: AppScope.of(context).session,
      calm: ZMotion.calm(context),
      backdrop: context.z.backdrop,
      page: RunningWorkoutPage(key: pageKey),
      from: from,
    ),
    (route) => !toTabs || route.isFirst,
  );

  /// With [minutes] the page starts with that time, else with the time from the
  /// start to now.
  static Future<void> finishWorkout(BuildContext context, {int? minutes}) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          settings: const RouteSettings(name: finishRouteName),
          builder: (_) => FinishPage(minutes: minutes),
        ),
      );

  static const finishRouteName = 'finish';

  /// A new workout, without [planId], can start inside the folder [folderId].
  static Future<void> plan(
    BuildContext context,
    String? planId, {
    String? folderId,
  }) => _push(context, PlanPage(planId: planId, folderId: folderId));

  /// Returns the ids of the chosen exercises, empty when closed.
  static Future<List<String>> pickExercises(
    BuildContext context, {
    bool single = false,
  }) async =>
      await _push<List<String>>(context, ExercisePickerPage(single: single)) ??
      const [];

  /// Chooses what takes the place of [replacing] in a workout, which holds
  /// [unavailable] already. Null when closed.
  static Future<String?> pickReplacement(
    BuildContext context, {
    required String replacing,
    required Set<String> unavailable,
  }) async => (await _push<List<String>>(
    context,
    ExercisePickerPage(
      single: true,
      replacing: replacing,
      unavailable: unavailable,
    ),
  ))?.firstOrNull;
  static Future<void> exerciseLibrary(BuildContext context) =>
      _push(context, const ExerciseLibraryPage());
  static Future<void> exerciseInfo(BuildContext context, String id) =>
      _push(context, ExerciseInfoPage(id: id));

  /// Returns the id of the new exercise, or null.
  /// [editId] opens an own exercise for editing.
  static Future<String?> ownExercise(
    BuildContext context, {
    String name = '',
    String? editId,
  }) => _push<String>(context, OwnExercisePage(name: name, editId: editId));
  static Future<void> strength(BuildContext context, {Muscle? muscle}) =>
      _push(context, StrengthPage(muscle: muscle));
  static Future<void> mood(BuildContext context) =>
      _push(context, const MoodPage());

  /// The same pages out of their cards on Insights, see [CardFace].
  static Future<void> strengthCard(BuildContext context) =>
      _fly(context, const StrengthPage());
  static Future<void> moodCard(BuildContext context) =>
      _fly(context, const MoodPage());
  static Future<void> volume(BuildContext context, {Muscle? muscle}) =>
      _push(context, VolumePage(muscle: muscle));
  static Future<void> weightLifted(BuildContext context) =>
      _push(context, const WeightLiftedPage());
  static Future<void> bodyWeight(BuildContext context) =>
      _push(context, const BodyWeightPage());
  static Future<void> history(BuildContext context) =>
      _push(context, const HistoryPage());
  static Future<void> workoutTime(BuildContext context) =>
      _push(context, const WorkoutTimePage());
  static Future<void> pastWorkout(BuildContext context, String id) =>
      _push(context, PastWorkoutPage(id: id));

  /// Every time of one workout. Opens on [workoutId], else on the latest.
  static Future<void> workoutProgress(
    BuildContext context,
    String planId, {
    String? workoutId,
  }) =>
      _push(context, WorkoutProgressPage(planId: planId, workoutId: workoutId));
  static Future<void> achievements(BuildContext context) =>
      _push(context, const AchievementsPage());

  /// Every reached medal of one [kind].
  static Future<void> allAchievements(BuildContext context, AwardKind kind) =>
      _push(context, AllMedalsPage(kind: kind));

  static Future<void> profile(BuildContext context) =>
      _push(context, const ProfilePage());

  static Future<void> plates(BuildContext context) =>
      _push(context, const PlatesPage());

  static Future<void> autoBackup(BuildContext context) =>
      _push(context, const AutoBackupPage());

  /// Closes every page and selects the Home tab.
  static void home(BuildContext context) => homeFrom(context)();

  /// [home] for later, when [context] may be gone.
  static VoidCallback homeFrom(BuildContext context) {
    final app = AppState.of(context);
    final navigator = Navigator.of(context);
    return () {
      if (!navigator.mounted) return;
      app.tab.value = ZTab.home;
      navigator.popUntil((route) => route.isFirst);
    };
  }

  static Future<void> _fly(BuildContext context, Widget page) =>
      CardFace.flies(context)
      ? Navigator.of(context).push(CardRoute<void>(builder: (_) => page))
      : _push(context, page);

  static Future<T?> _push<T>(BuildContext context, Widget page) =>
      Navigator.of(context).push(MaterialPageRoute<T>(builder: (_) => page));
}
