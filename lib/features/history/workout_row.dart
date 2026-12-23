import 'package:material_ui/material_ui.dart';

import '../../domain/cover_spec.dart';
import '../../domain/history.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/cover.dart';
import '../../ui/icons.dart';
import '../../ui/press.dart';
import 'history_texts.dart';

/// The face has its own width in the row, narrower than its drawing.
const _faceSize = 28.0;
const _faceSlot = 20.0;

/// A done workout with cover, [subtitle], time and mood.
class WorkoutRow extends StatelessWidget {
  const WorkoutRow(
    this.workout, {
    required this.subtitle,
    required this.onTap,
    super.key,
  });
  final PastWorkout workout;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final time = hoursText(workout.minutes);
    final mood = workout.mood;
    // With large text the time moves below the name (TY7).
    final stacked = MediaQuery.textScalerOf(context).scale(100) >= 130;
    final soft = ZText.small.copyWith(color: context.z.inkSoft);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: context.z.line)),
      ),
      child: ZTap(
        label: [
          workout.name,
          subtitle,
          time,
          if (mood != null) moodWords[mood - 1],
        ].join(', '),
        corner: ZSize.iconCorner,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: ZSize.rowWithPicture),
          padding: const EdgeInsets.only(top: 11, bottom: 9),
          child: Row(
            children: [
              WorkoutCover(workout.cover, size: ZSize.coverInRow),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      workout.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: ZText.name,
                    ),
                    Text(subtitle, style: soft),
                    if (stacked) Text(time, style: soft),
                  ],
                ),
              ),
              if (!stacked) ...[
                const SizedBox(width: 14),
                Text(time, style: soft),
              ],
              const SizedBox(width: 14),
              _face(context, mood),
            ],
          ),
        ),
      ),
    );
  }

  /// The slot stays without a mood, so that the times stand in one column.
  Widget _face(BuildContext context, int? mood) => SizedBox(
    width: _faceSlot,
    height: _faceSize,
    child: mood == null
        ? null
        : OverflowBox(
            minWidth: _faceSize,
            maxWidth: _faceSize,
            child: DefaultTextStyle.merge(
              style: ZText.body.copyWith(color: context.z.inkSoft),
              child: MoodFace(mood, size: _faceSize),
            ),
          ),
  );
}
