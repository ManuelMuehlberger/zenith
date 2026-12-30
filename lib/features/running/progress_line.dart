import 'package:material_ui/material_ui.dart';

import '../../domain/session.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';

const _height = 8.0;
const _corner = BorderRadius.all(Radius.circular(4));

/// One piece for each exercise, as wide as its number of sets.
class ProgressLine extends StatelessWidget {
  const ProgressLine({
    required this.exercises,
    required this.currentId,
    super.key,
  });
  final List<SessionExercise> exercises;

  /// The exercise in the window.
  final String? currentId;

  static int _done(SessionExercise exercise) =>
      exercise.sets.where((set) => set.logged != null).length;

  @override
  Widget build(BuildContext context) {
    var done = 0;
    var total = 0;
    for (final exercise in exercises) {
      done += _done(exercise);
      total += exercise.sets.length;
    }
    return Semantics(
      container: true,
      label: '$done of $total sets done',
      child: SizedBox(
        height: _height,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 4,
          children: [
            for (final exercise in exercises)
              if (exercise.sets.isNotEmpty)
                Expanded(
                  flex: exercise.sets.length,
                  child: _piece(context, exercise),
                ),
          ],
        ),
      ),
    );
  }

  Widget _piece(BuildContext context, SessionExercise exercise) {
    final z = context.z;
    final now = exercise.id == currentId && !exercise.isDone;
    return ClipRRect(
      borderRadius: _corner,
      child: ColoredBox(
        color: now
            ? context.art.running.openSets
            : context.art.running.laterSets,
        child: FractionallySizedBox(
          alignment: Alignment.centerLeft,
          widthFactor: _done(exercise) / exercise.sets.length,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: now ? z.accent : z.ink,
              borderRadius: _corner,
            ),
          ),
        ),
      ),
    );
  }
}
