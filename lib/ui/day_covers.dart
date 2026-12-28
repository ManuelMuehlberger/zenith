/// A day with more than one workout, in every calendar with covers.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../domain/cover.dart';
import '../domain/cover_spec.dart';
import '../domain/history.dart';
import '../domain/wording.dart';
import '../theme/zenith_tokens.dart';
import 'cover.dart';
import 'cover/cover_painting.dart';
import 'surfaces.dart';

/// The workouts of one day, the earliest first.
List<PastWorkout> inDayOrder(Iterable<PastWorkout> workouts) =>
    [...workouts]..sort((a, b) => a.startedAt.compareTo(b.startedAt));

/// The covers of a day, in [size]. Of two or more the first two show: the
/// earlier one in front at the lower left, the later one behind at the upper
/// right. A single one is as it always is.
class DayCovers extends StatelessWidget {
  const DayCovers(
    this.covers, {
    required this.size,
    required this.ground,
    this.ring = false,
    this.edge,
    super.key,
  });

  /// The earliest first.
  final List<CoverSpec> covers;
  final double size;

  /// The colour of the card, which parts the front cover from the one behind.
  final Color ground;

  /// The hairline for dark cards, as on [WorkoutCover].
  final bool ring;

  /// A thin edge that sets a white cover off from a white card.
  final Color? edge;

  static const _gap = 2.5;

  Widget _cover(CoverSpec spec, double side, double corner) {
    final cover = WorkoutCover(spec, size: side, corner: corner, ring: ring);
    final edge = this.edge;
    if (edge == null) return cover;
    return DecoratedBox(decoration: _outline(edge, 1, corner), child: cover);
  }

  static ShapeDecoration _outline(Color color, double width, double corner) =>
      ShapeDecoration(
        shape: RoundedRectangleBorder(
          side: BorderSide(
            color: color,
            width: width,
            strokeAlign: BorderSide.strokeAlignOutside,
          ),
          borderRadius: BorderRadius.circular(corner),
        ),
      );

  @override
  Widget build(BuildContext context) {
    if (covers.length == 1) {
      return _cover(covers.single, size, coverCorner(size));
    }
    // Of 40: 28 in front with a corner of 9, 26 behind with one of 8.
    final (front, frontCorner) = (size * 28 / 40, size * 9 / 40);
    return SizedBox.square(
      dimension: size,
      child: Stack(
        children: [
          Positioned(
            top: 0,
            right: 0,
            child: _cover(covers[1], size * 26 / 40, size * 8 / 40),
          ),
          Positioned(
            left: 0,
            bottom: 0,
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: _outline(ground, _gap, frontCorner),
              child: _cover(covers.first, front, frontCorner),
            ),
          ),
        ],
      ),
    );
  }
}

/// `Push day and Pull day`
String dayNames(List<PastWorkout> workouts) {
  final names = [for (final workout in workouts) workout.name];
  if (names.length < 2) return names.join();
  final last = names.removeLast();
  return '${names.join(', ')} and $last';
}

/// The workouts of a day with more than one, to open one of them.
void showDaySheet(
  BuildContext context, {
  required List<PastWorkout> workouts,
  required DateTime today,
  required ValueChanged<String> onWorkout,
}) {
  final day = inDayOrder(workouts);
  final minutes = day.fold(0, (sum, workout) => sum + workout.minutes);
  unawaited(
    showZSheet<void>(
      context,
      title: calendarDayText(day.first.startedAt, today),
      builder: (sheet) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              '${countText(day.length, 'workout')}, $minutes min',
              style: ZText.small.copyWith(color: sheet.z.inkSoft),
            ),
          ),
          for (final (index, workout) in day.indexed)
            ZRow(
              leading: WorkoutCover(workout.cover, size: ZSize.coverInRow),
              title: workout.name,
              subtitle:
                  '${hoursText(workout.minutes)}, '
                  '${timeOfDayText(workout.startedAt)}',
              arrow: true,
              divider: index < day.length - 1,
              onTap: () {
                Navigator.of(sheet).pop();
                onWorkout(workout.id);
              },
            ),
        ],
      ),
    ),
  );
}
