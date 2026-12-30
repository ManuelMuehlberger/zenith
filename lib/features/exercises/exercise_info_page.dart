import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/app_state.dart';
import '../../domain/exercise.dart';
import '../../domain/insights.dart';
import '../../domain/muscle.dart';
import '../../domain/profile.dart';
import '../../domain/stores.dart';
import '../../ui/controls.dart';
import '../../ui/icons.dart';
import '../../ui/surfaces.dart';
import 'exercise_hero.dart';
import 'exercise_measure.dart';
import 'exercise_menu.dart';
import 'exercise_sessions.dart';
import 'info_cards.dart';
import 'info_header.dart';
import 'media_deck.dart';
import 'muscle_card.dart';

/// Everything about one exercise: what it looks like, how it is done and the
/// own results over all workouts.
class ExerciseInfoPage extends StatefulWidget {
  const ExerciseInfoPage({required this.id, super.key});
  final String id;

  @override
  State<ExerciseInfoPage> createState() => _ExerciseInfoPageState();
}

class _ExerciseInfoPageState extends State<ExerciseInfoPage> {
  /// The workout picked in the chart.
  int? _day;
  var _stepsOpen = false;
  var _allWorkouts = false;

  /// The view of an exercise with the body weight, not kept.
  bool? _byWeight;

  /// Where the last touch outside the chart began.
  Offset? _down;
  ValueNotifier<Timeframe>? _timeframe;

  /// A day picked in one timeframe is let go in another.
  void _forgetDay() => setState(() => _day = null);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final timeframe = AppState.of(context).timeframe;
    if (timeframe == _timeframe) return;
    _timeframe?.removeListener(_forgetDay);
    _timeframe = timeframe..addListener(_forgetDay);
  }

  @override
  void dispose() {
    _timeframe?.removeListener(_forgetDay);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stores = AppScope.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([
        stores.exercises,
        stores.history,
        stores.insights,
        stores.profile,
      ]),
      builder: (context, _) => _page(context, stores),
    );
  }

  Widget _page(BuildContext context, AppStores stores) {
    // Null once it is deleted. Its workouts still lead here.
    final exercise = stores.exercises.byId(widget.id);
    final done = stores.history.workouts.any(
      (workout) => workout.exercises.any((e) => e.exercise.id == widget.id),
    );
    final report = done
        ? stores.insights.exercise(widget.id, _timeframe!.value)
        : null;
    return ZPage(
      header: InfoHeader(
        name: exercise?.name ?? report?.exercise.name ?? '',
        trailing: exercise != null && exercise.isOwn
            ? ZIconButton(
                ZIcon.moreHorizontal,
                label: 'More options',
                onPressed: () => showExerciseMenu(context, exercise),
              )
            : null,
      ),
      children: _cards(
        stores,
        exercise,
        // Only warm-ups are no results.
        report != null && report.sessions.isNotEmpty ? report : null,
      ),
    );
  }

  List<Widget> _cards(
    AppStores stores,
    ExerciseInfo? exercise,
    ExerciseReport? report,
  ) {
    // A deleted exercise is still known from its workouts.
    final equipment = exercise?.equipment ?? report?.exercise.equipment;
    final media = [
      if (exercise?.imagePath case final path?) PictureCard(path),
      if (exercise?.main case final main?
          when exercise!.kind != ExerciseKind.cardio)
        MuscleCard(
          main: main,
          helpers: exercise.helpers,
          parts: exercise.parts,
          alsoWorks: exercise.alsoWorks,
          shape: stores.profile.profile?.figure ?? FigureShape.female,
          equipment: equipment,
        ),
    ];
    final onMuscles = media.any((card) => card is MuscleCard);
    final how = [
      if (exercise != null && exercise.steps.isNotEmpty)
        StepsCard(
          exercise.steps,
          open: _stepsOpen,
          onToggle: report == null
              ? null
              : () => setState(() => _stepsOpen = !_stepsOpen),
        ),
      if (exercise != null && exercise.note.isNotEmpty) NoteCard(exercise.note),
    ];
    final strength = [
      if (report != null)
        ..._results(stores, report)
      else if (exercise != null)
        const ChartStartsCard(),
    ];
    return [
      if (media.isNotEmpty) MediaDeck(cards: media),
      if (!onMuscles && equipment != null)
        ZCard(child: EquipmentRow(equipment)),
      // Without anything to look at, the page starts with the chart.
      if (media.isEmpty && report != null) ...[
        ...strength,
        ...how,
      ] else ...[
        ...how,
        ...strength,
      ],
    ];
  }

  List<Widget> _results(AppStores stores, ExerciseReport report) {
    final frame = _timeframe!.value;
    final unit = stores.profile.profile?.unit ?? WeightUnit.kg;
    final today = stores.now();
    // A workout deleted elsewhere takes its step with it.
    final charted = ExerciseMeasure.of(
      report,
      frame,
      today,
    ).charted(report.sessions, frame, today);
    // Both views have the same workouts, so a picked day stays.
    return [
      _releasing(
        ExerciseHero(
          report: report,
          frame: frame,
          unit: unit,
          today: today,
          selected: (_day ?? 0) < charted.length ? _day : null,
          onSelected: (index) => setState(() => _day = index),
          onFrame: (chosen) => _timeframe!.value = chosen,
          byWeight: _byWeight,
          onByWeight: (chosen) => setState(() => _byWeight = chosen),
        ),
      ),
      ExerciseSessions(
        sessions: report.sessions,
        unit: unit,
        today: today,
        equipment: report.exercise.equipment,
        open: _allWorkouts,
        onToggle: () => setState(() => _allWorkouts = !_allWorkouts),
      ),
    ];
  }

  /// A tap outside the chart lets the picked day go. A scroll does not.
  Widget _releasing(Widget card) => TapRegion(
    onTapOutside: (event) => _down = event.position,
    onTapUpOutside: (event) {
      final down = _down;
      if (_day == null || down == null) return;
      if ((event.position - down).distance < kTouchSlop) _forgetDay();
    },
    child: card,
  );
}
