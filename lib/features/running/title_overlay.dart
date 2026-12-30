import 'dart:math';
import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../../domain/cover_spec.dart';
import '../../domain/plan.dart';
import '../../domain/session.dart';
import '../../domain/stores.dart';
import '../../domain/wording.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/cover.dart';
import '../../ui/second_ticker.dart';
import 'running_header.dart';

/// The cover at the start and in the header.
const _large = 148.0;
const _small = 40.0;

/// Below this the large cover is not worth showing.
const _smallest = 64.0;

/// The room around the large cover: above it, to the name, to the line below
/// and to the card.
const _top = 12.0;
const _underCover = 12.0;
const _underName = 3.0;
const _underText = 23.0;

/// The name in the header is the large one, scaled down to the size of a label.
const _headerScale = 17 / 28;

/// "5 exercises, about 50 min".
String startText(RunningWorkout workout) {
  final minutes = plannedMinutes(
    WorkoutPlan(
      id: workout.id,
      name: workout.name,
      style: workout.style,
      color: workout.color,
      exercises: [
        for (final exercise in workout.exercises)
          PlannedExercise(
            id: exercise.id,
            exercise: exercise.exercise,
            restSeconds: exercise.restSeconds,
            sets: [for (final set in exercise.sets) set.planned],
          ),
      ],
    ),
  );
  final count = countText(workout.exercises.length, 'exercise');
  return minutes == 0 ? count : '$count, about ${hoursText(minutes)}';
}

/// The sizes of the header and of the start above the first card.
class TitleSizes {
  /// [card] is the least height of the first card, which the large cover must
  /// leave free above [bottom].
  factory TitleSizes(
    BuildContext context, {
    required double height,
    double card = 0,
    double bottom = 0,
  }) {
    final scaler = MediaQuery.textScalerOf(context);
    final name = scaler.clamp(maxScaleFactor: 1.3).scale(28) * 1.1;
    final time = scaler.scale(13) * 1.25;
    final sub = scaler.scale(15) * 1.25;
    final row = max(
      ZSize.workoutHeader,
      name * _headerScale + _underName + time + 10,
    );
    // On a low window the cover gets smaller, and then goes.
    final around = _top + _underCover + name + _underName + sub + _underText;
    final left = height - row - progressHeight - around;
    final cover = [_large, left - 320, left - card - bottom].reduce(min);
    return TitleSizes._(
      row: row,
      cover: cover < _smallest ? 0 : cover,
      coverSpace: cover < _smallest ? 0 : cover + around - _top,
      name: name,
      time: time,
    );
  }

  const TitleSizes._({
    required this.row,
    required this.cover,
    required this.coverSpace,
    required this.name,
    required this.time,
  });

  /// The height of the header row.
  final double row;

  /// The size of the large cover, 0 when there is no room for it.
  final double cover;

  /// How much lower the first card stands below the large cover.
  final double coverSpace;

  /// Line heights of the large name and of the time.
  final double name;
  final double time;
}

/// The cover, name and time of the workout. At [shown] 0 they are large above
/// the first card, at 1 they are in the header.
class TitleOverlay extends StatelessWidget {
  const TitleOverlay({
    required this.workout,
    required this.sizes,
    required this.now,
    required this.shown,
    super.key,
  });
  final RunningWorkout workout;
  final TitleSizes sizes;
  final Clock now;
  final double shown;

  @override
  Widget build(BuildContext context) =>
      LayoutBuilder(builder: (context, box) => _at(context, box.maxWidth));

  double _textWidth(
    BuildContext context,
    String text,
    TextStyle style,
    TextScaler scaler,
  ) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: DefaultTextStyle.of(context).style.merge(style),
      ),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  Widget _at(BuildContext context, double width) {
    final q = shown;
    final e = q * q * (3 - 2 * q);
    final scaler = MediaQuery.textScalerOf(context);
    final titleScaler = scaler.clamp(maxScaleFactor: 1.3);
    // With large text the picture makes room for the words.
    final mark = scaler.scale(10) >= 13 ? 0.0 : _small + 10;
    final finish =
        _textWidth(context, 'Finish', ZText.smallStrong, scaler) + 32;
    final room = width - 54 - finish - ZSize.margin - 8 - mark;
    final natural = _textWidth(
      context,
      workout.name,
      ZText.title,
      titleScaler,
    ).ceilToDouble();
    final nameEnd = min(natural * _headerScale, room);
    final time = clockText(now().difference(workout.startedAt));
    final timeWidth = _textWidth(context, time, ZText.tiny, scaler);
    final group = mark + max(nameEnd, timeWidth);
    final left = ((width - group) / 2).clamp(
      56.0,
      max(56.0, width - ZSize.margin - finish - 8 - group),
    );
    final textTop =
        (sizes.row - sizes.name * _headerScale - _underName - sizes.time) / 2;

    // The large start, below the header.
    final below = sizes.row + progressHeight;
    final coverTop = below + _top;
    final nameTop = coverTop + sizes.cover + _underCover;
    final nameStart = min(natural, width - 40);

    final size = lerpDouble(sizes.cover, _small, e)!;
    final nameWidth = lerpDouble(nameStart, nameEnd / _headerScale, e)!;
    final startShown = sizes.cover > 0 && q < 1;
    final coverOpacity = mark > 0 ? 1.0 : 1 - e;
    final fade = (((2 * q - 1).abs() * 1.6) - 0.6).clamp(0.0, 1.0);
    final timeThere = sizes.cover > 0 ? fade : 1.0;
    return Stack(
      children: [
        if (size > 0 && (mark > 0 || startShown))
          Positioned(
            left: lerpDouble((width - sizes.cover) / 2, left, e),
            top: lerpDouble(coverTop, (sizes.row - _small) / 2, e),
            child: IgnorePointer(
              child: Opacity(
                opacity: coverOpacity,
                child: _Cover(workout: workout, size: size, shadow: 1 - e),
              ),
            ),
          ),
        Positioned(
          left: lerpDouble((width - nameStart) / 2, left + mark, e),
          top: sizes.cover > 0 ? lerpDouble(nameTop, textTop, e) : textTop,
          width: nameWidth,
          child: IgnorePointer(
            child: Transform.scale(
              scale: sizes.cover > 0
                  ? lerpDouble(1, _headerScale, e)
                  : _headerScale,
              alignment: Alignment.topLeft,
              child: Semantics(
                header: true,
                child: Text(
                  workout.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler: titleScaler,
                  style: ZText.title.copyWith(color: context.z.ink),
                ),
              ),
            ),
          ),
        ),
        if (startShown && q < 1 / 3)
          Positioned(
            left: 20,
            right: 20,
            top: nameTop + sizes.name + _underName,
            child: IgnorePointer(
              child: Opacity(
                opacity: 1 - 3 * q,
                child: Text(
                  startText(workout),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ZText.small.copyWith(color: context.z.inkSoft),
                ),
              ),
            ),
          ),
        Positioned(
          // In the middle of the header while the name is not there.
          left: sizes.cover > 0 && q < 0.5 ? 0 : left + mark,
          right: sizes.cover > 0 && q < 0.5 ? 0 : null,
          top: sizes.cover > 0 && q < 0.5
              ? (sizes.row - sizes.time) / 2
              : textTop + sizes.name * _headerScale + _underName,
          child: IgnorePointer(
            child: Opacity(
              opacity: timeThere,
              child: SecondTicker(
                anchor: workout.startedAt,
                now: now,
                builder: (context) => Text(
                  clockText(now().difference(workout.startedAt)),
                  textAlign: sizes.cover > 0 && q < 0.5
                      ? TextAlign.center
                      : TextAlign.start,
                  style: ZText.tiny.copyWith(
                    color: context.z.ink,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The large cover scaled down, so that it is not drawn again for each size.
class _Cover extends StatelessWidget {
  const _Cover({
    required this.workout,
    required this.size,
    required this.shadow,
  });
  final RunningWorkout workout;
  final double size;
  final double shadow;

  @override
  Widget build(BuildContext context) {
    // The corner is 24 when large and 11 in the header.
    final corner = BorderRadius.all(
      Radius.circular(lerpDouble(11, 24, shadow)!),
    );
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: corner,
        boxShadow: shadow == 0
            ? null
            : [
                for (final full in context.art.shadows.startCover)
                  full.copyWith(
                    color: full.color.withValues(alpha: full.color.a * shadow),
                  ),
              ],
      ),
      child: ClipRRect(
        borderRadius: corner,
        child: FittedBox(child: WorkoutCover(workout.cover, size: _large)),
      ),
    );
  }
}
