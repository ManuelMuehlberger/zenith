import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/insights.dart';
import '../domain/wording.dart';
import '../theme/palettes.dart';
import '../theme/zenith_tokens.dart';
import 'icons.dart';
import 'surfaces.dart';
import 'text_scale.dart';

/// The way to every time of a workout: how often it was done and small bars of
/// the last times. Show it only for a workout done twice or more.
class ZProgressCard extends StatelessWidget {
  const ZProgressCard(
    this.progress, {
    required this.today,
    required this.onTap,
    this.workoutId,
    super.key,
  });
  final WorkoutProgress progress;
  final DateTime today;
  final VoidCallback onTap;

  /// The time whose bar is orange. Null means the latest.
  final String? workoutId;

  /// How many of the last times have a bar.
  static const shown = 12;

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    final times = progress.times;
    final since = timesSinceText(times.length, times.first.startedAt, today);
    final values = progress.bars;
    final first = math.max(0, values.length - shown);
    final chosen = workoutId == null
        ? values.length - 1
        : times.indexWhere((time) => time.id == workoutId);
    // With large text the bars move below the words (TY7).
    final stacked = hasLargeText(context);
    final words = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 2,
      children: [
        const Text('Progress', style: ZText.label),
        Text(since, style: ZText.small.copyWith(color: z.inkSoft)),
      ],
    );
    final bars = CustomPaint(
      size: const Size(112, 40),
      painter: _MiniBars(
        values: values.sublist(first),
        chosen: chosen - first,
        color: context.art.chart.bar,
        chosenColor: z.accent,
      ),
    );
    return ZCard(
      padding: const EdgeInsets.fromLTRB(18, 14, 14, 14),
      semanticLabel: 'Progress, $since',
      onTap: onTap,
      child: ExcludeSemantics(
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            spacing: 10,
            children: [
              Expanded(
                child: stacked
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 8,
                        children: [words, bars],
                      )
                    : words,
              ),
              if (!stacked) bars,
              ZGlyph(ZIcon.next, size: 18, color: z.inkSoft),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bars in twelve places, the newest at the right.
class _MiniBars extends CustomPainter {
  const _MiniBars({
    required this.values,
    required this.chosen,
    required this.color,
    required this.chosenColor,
  });
  final List<double> values;
  final int chosen;
  final Color color;
  final Color chosenColor;

  @override
  void paint(Canvas canvas, Size size) {
    final slot = size.width / ZProgressCard.shown;
    final top = values.fold<double>(0, math.max);
    final empty = ZProgressCard.shown - values.length;
    for (final (index, value) in values.indexed) {
      final height = top <= 0 ? 3.0 : math.max(3.0, value / top * size.height);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            (empty + index) * slot,
            size.height - height,
            slot - 2.5,
            height,
          ),
          const Radius.circular(1.5),
        ),
        Paint()..color = index == chosen ? chosenColor : color,
      );
    }
  }

  @override
  bool shouldRepaint(_MiniBars old) =>
      chosen != old.chosen ||
      color != old.color ||
      chosenColor != old.chosenColor ||
      !listEquals(values, old.values);
}
