import 'package:material_ui/material_ui.dart';

import '../domain/insights.dart';
import '../theme/palettes.dart';
import '../theme/zenith_tokens.dart';

// Shells from F2 with the final sizes, labels and callbacks. C6 draws them.

/// Bars with an optional usual band. Dragging selects a bar.
class ZBars extends StatelessWidget {
  const ZBars({
    required this.values,
    this.selected,
    this.highlighted = const {},
    this.usual,
    this.height = 130,
    this.onSelected,
    required this.describe,
    this.onOrange = false,
    super.key,
  });
  final List<double> values;
  final int? selected;
  final Set<int> highlighted;
  final UsualRange? usual;
  final double height;
  final ValueChanged<int?>? onSelected;
  final String Function(int) describe;
  final bool onOrange;

  @override
  Widget build(BuildContext context) {
    if (values.isEmpty) return SizedBox(height: height);
    final z = context.z;
    var top = usual?.high ?? 0;
    for (final value in values) {
      if (value > top) top = value;
    }
    final current = selected ?? values.length - 1;
    final select = onSelected;
    final bars = Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      spacing: 4,
      children: [
        for (final (index, value) in values.indexed)
          Expanded(
            child: Container(
              height: top <= 0 ? 3 : (height * value / top).clamp(3, height),
              color: index == selected || highlighted.contains(index)
                  ? (onOrange ? z.card : z.accent)
                  : z.ink,
            ),
          ),
      ],
    );
    return Semantics(
      container: true,
      value: describe(current),
      increasedValue: describe((current + 1).clamp(0, values.length - 1)),
      decreasedValue: describe((current - 1).clamp(0, values.length - 1)),
      onIncrease: select == null || current >= values.length - 1
          ? null
          : () => select(current + 1),
      onDecrease: select == null || current <= 0
          ? null
          : () => select(current - 1),
      child: LayoutBuilder(
        builder: (context, box) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTapUp: select == null
              ? null
              : (tap) {
                  final index =
                      (tap.localPosition.dx / box.maxWidth * values.length)
                          .floor()
                          .clamp(0, values.length - 1);
                  select(index == selected ? null : index);
                },
          child: SizedBox(height: height, child: bars),
        ),
      ),
    );
  }
}

/// The part from [highlightFrom] on is orange, the rest dark.
class ZLine extends StatelessWidget {
  const ZLine({
    required this.points,
    required this.highlightFrom,
    this.others = const [],
    this.height = 150,
    this.axes = true,
    required this.semanticLabel,
    super.key,
  });
  final List<StrengthPoint> points;
  final DateTime highlightFrom;
  final List<List<StrengthPoint>> others;
  final double height;
  final bool axes;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: semanticLabel,
    child: SizedBox(
      height: height,
      child: Center(child: Container(height: 3, color: context.z.accent)),
    ),
  );
}

/// The small gauge in a muscle row.
class UsualGauge extends StatelessWidget {
  const UsualGauge({
    required this.value,
    required this.max,
    this.usual,
    super.key,
  });
  final double value;
  final double max;
  final UsualRange? usual;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      height: 18,
      child: Stack(
        alignment: Alignment.centerLeft,
        children: [
          Container(height: 4, color: ChartPalette.track),
          FractionallySizedBox(
            widthFactor: max <= 0 ? 0 : (value / max).clamp(0, 1),
            child: Container(height: 8, color: context.z.accent),
          ),
        ],
      ),
    ),
  );
}

class ZCalendarDay {
  const ZCalendarDay({
    required this.date,
    required this.cover,
    this.label = '',
  });
  final DateTime date;
  final Widget cover;
  final String label;
}

/// Weeks from Monday to Sunday with covers on the days that had a workout.
class ZCalendar extends StatelessWidget {
  const ZCalendar({
    required this.from,
    required this.to,
    required this.today,
    required this.days,
    required this.onTap,
    this.onDark = false,
    super.key,
  });
  final DateTime from;
  final DateTime to;
  final DateTime today;
  final List<ZCalendarDay> days;
  final ValueChanged<DateTime> onTap;
  final bool onDark;

  static DateTime _dayOf(DateTime time) =>
      DateTime(time.year, time.month, time.day);

  Widget _cell(BuildContext context, DateTime date, ZCalendarDay? day) {
    final ink = onDark ? context.z.onNight : context.z.ink;
    final cell = SizedBox(
      height: ZSize.coverInRow,
      child: Center(
        child:
            day?.cover ??
            (date.isBefore(_dayOf(from)) || date.isAfter(_dayOf(to))
                ? null
                : Text(
                    '${date.day}',
                    style: ZText.tiny.copyWith(
                      color: ink,
                      decoration: date == _dayOf(today)
                          ? TextDecoration.underline
                          : null,
                    ),
                  )),
      ),
    );
    if (day == null) return cell;
    return Semantics(
      button: true,
      label: day.label,
      onTap: () => onTap(day.date),
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onTap(day.date),
        child: cell,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final byDate = {for (final day in days) _dayOf(day.date): day};
    final start = DateTime(
      from.year,
      from.month,
      from.day - (from.weekday - DateTime.monday),
    );
    final weeks = <Widget>[];
    for (var offset = 0; ; offset += 7) {
      final monday = DateTime(start.year, start.month, start.day + offset);
      if (monday.isAfter(to)) break;
      weeks.add(
        Row(
          children: [
            for (var weekday = 0; weekday < 7; weekday++)
              Expanded(
                child: Builder(
                  builder: (context) {
                    final date = DateTime(
                      monday.year,
                      monday.month,
                      monday.day + weekday,
                    );
                    return _cell(context, date, byDate[date]);
                  },
                ),
              ),
          ],
        ),
      );
    }
    return Column(mainAxisSize: MainAxisSize.min, children: weeks);
  }
}

/// Three months as dots, for the workouts card on Home.
class DotMonths extends StatelessWidget {
  const DotMonths({required this.today, required this.workoutDays, super.key});
  final DateTime today;
  final Set<DateTime> workoutDays;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      height: 124,
      child: Row(
        children: [
          for (var back = 2; back >= 0; back--)
            Expanded(
              child: _month(context, DateTime(today.year, today.month - back)),
            ),
        ],
      ),
    ),
  );

  Widget _month(BuildContext context, DateTime month) {
    final length = DateTime(month.year, month.month + 1, 0).day;
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (var day = 1; day <= length; day++)
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color:
                  workoutDays.any(
                    (d) =>
                        d.year == month.year &&
                        d.month == month.month &&
                        d.day == day,
                  )
                  ? ChartPalette.dotOn
                  : ChartPalette.dotOff,
            ),
          ),
      ],
    );
  }
}

/// One orange disc per workout this week, dashed for open ones.
class GoalDiscs extends StatelessWidget {
  const GoalDiscs({
    required this.done,
    required this.goal,
    this.landing,
    super.key,
  });
  final int done;
  final int goal;
  final int? landing;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$done of $goal workouts this week',
    child: Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (var index = 0; index < (done > goal ? done : goal); index++)
          Container(
            width: 43,
            height: 43,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: index < done ? context.z.accent : null,
              border: index < done
                  ? null
                  : Border.all(color: context.z.dashed, width: 2),
            ),
          ),
      ],
    ),
  );
}

/// A flat disc for now. [progress] draws an open medal.
class Medal extends StatelessWidget {
  const Medal({
    required this.value,
    required this.unit,
    required this.kind,
    required this.size,
    this.progress,
    this.turn = 0,
    super.key,
  });
  final String value;
  final String unit;
  final MedalKind kind;
  final double size;
  final double? progress;
  final double turn;

  @override
  Widget build(BuildContext context) {
    final (disc, ink) = progress != null
        ? (context.z.page, context.z.inkSoft)
        : switch (kind) {
            MedalKind.record => (MedalPalette.record, MedalPalette.onRecord),
            MedalKind.weeks => (MedalPalette.weeks, MedalPalette.onWeeks),
            MedalKind.workouts => (
              MedalPalette.workouts,
              MedalPalette.onWorkouts,
            ),
          };
    return Semantics(
      label: '$value $unit',
      excludeSemantics: true,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: disc,
          border: progress == null
              ? null
              : Border.all(color: MedalPalette.track, width: 5),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                value,
                style: ZText.number.copyWith(fontSize: size * 0.27, color: ink),
              ),
              Text(unit, style: ZText.tiny.copyWith(color: ink)),
            ],
          ),
        ),
      ),
    );
  }
}

enum MedalKind { record, weeks, workouts }
