import 'package:material_ui/material_ui.dart';

import '../../domain/exercise.dart';
import '../../domain/history.dart';
import '../../domain/profile.dart';
import '../../domain/set_kind.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/icons.dart';
import '../../ui/surfaces.dart';

/// The best set and how often the exercise was done.
typedef OwnResults = ({String best, int workouts});

/// Null when the exercise is in no workout. The best is the heaviest weight,
/// without weights the most reps, for cardio the longest time.
OwnResults? resultsOf(
  ExerciseInfo exercise,
  List<PastWorkout> history,
  WeightUnit unit,
) {
  var workouts = 0;
  var kg = 0.0;
  var reps = 0;
  var seconds = 0;
  for (final workout in history) {
    var done = false;
    for (final past in workout.exercises) {
      if (past.exercise.id != exercise.id) continue;
      for (final set in measuredSets(past.sets)) {
        done = true;
        if (set.kg > kg) kg = set.kg;
        if (set.reps > reps) reps = set.reps;
        if (set.seconds > seconds) seconds = set.seconds;
      }
    }
    if (done) workouts++;
  }
  if (workouts == 0) return null;
  final best = exercise.kind == ExerciseKind.cardio
      ? clockText(Duration(seconds: seconds))
      : kg > 0
      ? weightText(kg, unit)
      : countText(reps, 'rep');
  return (best: best, workouts: workouts);
}

/// The orange card of one exercise. [onTap] opens its progress.
class ResultsCard extends StatelessWidget {
  const ResultsCard({required this.results, this.onTap, super.key});
  final OwnResults results;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => ZCard(
    surface: ZSurface.orange,
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
    onTap: onTap,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 68),
      child: Row(
        children: [
          Expanded(
            child: Wrap(
              spacing: 28,
              runSpacing: 8,
              children: [
                _value(results.best, 'best'),
                _value(
                  numberText(results.workouts),
                  results.workouts == 1 ? 'workout' : 'workouts',
                ),
              ],
            ),
          ),
          if (onTap != null) const ZGlyph(ZIcon.next, size: 18, stroke: 2.4),
        ],
      ),
    ),
  );

  Widget _value(String value, String word) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(value, style: ZText.heading.copyWith(height: 1.25)),
      // The line is as high as one of body text, as in the design.
      Text(
        word,
        style: ZText.small,
        strutStyle: StrutStyle.fromTextStyle(
          ZText.body,
          forceStrutHeight: true,
        ),
      ),
    ],
  );
}
