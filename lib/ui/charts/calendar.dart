import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../domain/calendar.dart';
import '../../domain/wording.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../press.dart';

class ZCalendarDay {
  const ZCalendarDay({
    required this.date,
    required this.cover,
    this.label = '',
    this.gold = false,
  });
  final DateTime date;
  final Widget cover;
  final String label;

  /// A gold frame with a soft glow around the cover (CO7).
  final bool gold;
}

/// Weeks from Monday to Sunday with covers on the days that had a workout.
/// The week starts on Monday in every region. A [compact] one has lower rows.
class ZCalendar extends StatelessWidget {
  const ZCalendar({
    required this.from,
    required this.to,
    required this.today,
    required this.days,
    required this.onTap,
    this.onDark = false,
    this.compact = false,
    super.key,
  });
  final DateTime from;
  final DateTime to;
  final DateTime today;
  final List<ZCalendarDay> days;
  final ValueChanged<DateTime> onTap;
  final bool onDark;
  final bool compact;

  static DateTime _dayOf(DateTime time) =>
      DateTime(time.year, time.month, time.day);

  @override
  Widget build(BuildContext context) {
    final soft = onDark ? context.z.onNightSoft : context.z.inkSoft;
    final byDate = {for (final day in days) _dayOf(day.date): day};
    final end = _dayOf(to);
    final shown = days
        .where((d) => !d.date.isBefore(_dayOf(from)))
        .where((d) => !_dayOf(d.date).isAfter(end))
        .length;
    final weeks = <Widget>[];
    for (
      var monday = mondayOf(from);
      !monday.isAfter(end);
      monday = DateTime(monday.year, monday.month, monday.day + 7)
    ) {
      weeks.add(_week(context, monday, byDate, soft));
    }
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: countText(shown, 'workout'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(child: _weekdays(soft)),
          ...weeks,
        ],
      ),
    );
  }

  Widget _weekdays(Color color) => ConstrainedBox(
    constraints: BoxConstraints(minHeight: compact ? 0 : 22),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // The first of January 2024 was a Monday.
        for (var day = 1; day <= 7; day++)
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                dayText(
                  DateTime(2024, 1, day),
                  DateTime(2024, 12, 31),
                ).split(' ').first,
                style: ZText.tiny.copyWith(color: color),
              ),
            ),
          ),
      ],
    ),
  );

  Widget _week(
    BuildContext context,
    DateTime monday,
    Map<DateTime, ZCalendarDay> byDate,
    Color soft,
  ) {
    final scaler = MediaQuery.textScalerOf(context);
    final height = math.max(
      compact ? ZSize.touch : 48.0,
      scaler.scale(15) * 2 + 4,
    );
    return SizedBox(
      height: height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var weekday = 0; weekday < 7; weekday++)
            Expanded(
              child: _cell(
                context,
                DateTime(monday.year, monday.month, monday.day + weekday),
                byDate,
                soft,
              ),
            ),
        ],
      ),
    );
  }

  Widget _cell(
    BuildContext context,
    DateTime date,
    Map<DateTime, ZCalendarDay> byDate,
    Color soft,
  ) {
    if (date.isBefore(_dayOf(from)) || date.isAfter(_dayOf(to))) {
      return const SizedBox();
    }
    final day = byDate[date];
    if (day == null) return _number(context, date, soft);
    return ZTap(
      label: day.label,
      onTap: () => onTap(day.date),
      corner: ZSize.iconCorner,
      onDark: onDark,
      child: Center(
        // One gold thing, so its frame takes the place of today's ring.
        child: day.gold
            ? _framed(context, day.cover)
            : date == _dayOf(today)
            ? CustomPaint(
                foregroundPainter: _TodayRing(
                  onDark ? context.z.training : context.z.card,
                  context.z.accent,
                ),
                child: day.cover,
              )
            : day.cover,
      ),
    );
  }

  Widget _framed(BuildContext context, Widget cover) => Container(
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(
      gradient: context.z.goldFrame,
      // A cover of 38 has a corner of 9.5.
      borderRadius: const BorderRadius.all(Radius.circular(12.5)),
      boxShadow: ZShadows.goldGlow,
    ),
    child: cover,
  );

  Widget _number(BuildContext context, DateTime date, Color color) {
    final isToday = date == _dayOf(today);
    final size = math.max(36.0, MediaQuery.textScalerOf(context).scale(15) * 2);
    return ExcludeSemantics(
      excluding: !isToday,
      child: Center(
        child: Container(
          width: size,
          height: size,
          padding: const EdgeInsets.all(3),
          alignment: Alignment.center,
          decoration: isToday
              ? BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: context.z.accent, width: 2),
                )
              : null,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '${date.day}',
              style: ZText.small.copyWith(
                color: color,
                fontVariations: isToday
                    ? const [FontVariation('wght', 750)]
                    : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Marks today's cover: a gap in the colour of the card, then the accent. Drawn
/// around the cover, so that it takes no room.
class _TodayRing extends CustomPainter {
  const _TodayRing(this.gap, this.accent);
  final Color gap;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final cover = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(size.width / 4),
    );
    Paint stroke(Color color) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = color;
    canvas
      ..drawRRect(cover.inflate(1), stroke(gap))
      ..drawRRect(cover.inflate(3), stroke(accent));
  }

  @override
  bool shouldRepaint(_TodayRing old) => gap != old.gap || accent != old.accent;
}
