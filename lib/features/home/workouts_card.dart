import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/cover_spec.dart';
import '../../domain/history.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/charts.dart';
import '../../ui/cover.dart';
import '../../ui/icons.dart';
import '../../ui/press.dart';
import '../../ui/surfaces.dart';
import 'home_data.dart';
import 'open_calendar.dart';

/// Three months as dots and the last workout. It opens in place to the
/// calendar and stays open while the page scrolls.
class WorkoutsCard extends StatefulWidget {
  const WorkoutsCard({
    required this.today,
    required this.history,
    required this.onWorkout,
    required this.onHistory,
    this.goldDay,
    super.key,
  });
  final DateTime today;

  /// Newest first, not empty.
  final List<PastWorkout> history;
  final ValueChanged<String> onWorkout;
  final VoidCallback onHistory;
  final GoldDay? goldDay;

  @override
  State<WorkoutsCard> createState() => _WorkoutsCardState();
}

class _WorkoutsCardState extends State<WorkoutsCard>
    with AutomaticKeepAliveClientMixin {
  /// Room kept around the opened card when it scrolls into view.
  static const double _clear = 12;

  var _open = false;
  DateTime? _month;
  var _chosen = false;

  @override
  bool get wantKeepAlive => true;

  void _toggle() {
    setState(() {
      _open = !_open;
      _chosen = false;
    });
    if (!_open) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _reveal());
  }

  /// Scrolls until the whole card shows, but never its top out of sight.
  void _reveal() {
    if (!mounted) return;
    final position = Scrollable.maybeOf(context)?.position;
    final box = context.findRenderObject();
    if (position == null || box == null) return;
    final viewport = RenderAbstractViewport.of(box);
    // The page reaches under the running bar.
    final covered = MediaQuery.paddingOf(context).bottom;
    final bottom = viewport.getOffsetToReveal(box, 1).offset + covered + _clear;
    final top = viewport.getOffsetToReveal(box, 0).offset - _clear;
    final target = math.min(math.min(bottom, top), position.maxScrollExtent);
    if (target <= position.pixels) return;
    if (ZMotion.calm(context)) {
      position.jumpTo(target);
    } else {
      position.animateTo(target, duration: ZMotion.card, curve: ZMotion.settle);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return ZCard(
      surface: ZSurface.night,
      padding: EdgeInsets.zero,
      child: _open ? _grown(context) : _closed(context),
    );
  }

  Widget _grown(BuildContext context) {
    final calendar = OpenCalendar(
      today: widget.today,
      history: widget.history,
      month: _month ?? DateTime(widget.today.year, widget.today.month),
      onMonth: (month) => setState(() {
        _month = month;
        _chosen = false;
      }),
      goldDay: widget.goldDay,
      chosen: _chosen,
      onChoose: () => setState(() => _chosen = true),
      onClose: _toggle,
      onWorkout: widget.onWorkout,
      onHistory: widget.onHistory,
    );
    if (ZMotion.calm(context)) return calendar;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: ZMotion.sheet,
      curve: Curves.easeOut,
      builder: (context, shown, child) => Opacity(
        opacity: shown,
        child: Transform.translate(
          offset: Offset(0, -8 * (1 - shown)),
          child: child,
        ),
      ),
      child: calendar,
    );
  }

  Widget _closed(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [_dots(context), _last(context, widget.history.first)],
    ),
  );

  Widget _dots(BuildContext context) {
    final today = widget.today;
    final first = DateTime(today.year, today.month - 2);
    final days = {for (final w in widget.history) w.startedAt};
    final counts =
        [
          for (var back = 2; back >= 0; back--)
            DateTime(today.year, today.month - back),
        ].map((month) {
          final count = days
              .where((d) => d.year == month.year && d.month == month.month)
              .length;
          return '${monthName(month)}, ${countText(count, 'workout')}';
        });
    return ZTap(
      label:
          'Workouts from ${monthName(first)} to ${monthName(today)}. '
          'Open the calendar',
      value: [
        ...counts,
        if (widget.goldDay case final gold?)
          '${gold.title} on ${longDayText(gold.day, today)}',
      ].join(', '),
      onTap: _toggle,
      corner: ZSize.iconCorner,
      onDark: true,
      child: Stack(
        // The dots at the edge glow past their box.
        clipBehavior: Clip.none,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 14, bottom: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 14,
              children: [
                const Text('Workouts', style: ZText.label),
                DotMonths(
                  today: today,
                  workoutDays: days,
                  goldDay: widget.goldDay?.day,
                ),
              ],
            ),
          ),
          Positioned(
            top: 16,
            // The arrow stands 16 from the edge of the card.
            right: -2,
            child: ZGlyph(ZIcon.expand, size: 18, color: context.z.onNightSoft),
          ),
        ],
      ),
    );
  }

  Widget _last(BuildContext context, PastWorkout workout) {
    final z = context.z;
    final day = dayText(workout.startedAt, widget.today);
    final time = hoursText(workout.minutes);
    final soft = ZText.small.copyWith(color: z.onNightSoft);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: z.nightRaised)),
      ),
      child: ZTap(
        label: '${workout.name}, $day, $time',
        onTap: () => widget.onWorkout(workout.id),
        corner: ZSize.iconCorner,
        onDark: true,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 67),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 9.5),
            child: Row(
              children: [
                WorkoutCover(workout.cover, size: ZSize.coverInRow, ring: true),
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
                      Text(day, style: soft),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Text(time, style: soft),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
