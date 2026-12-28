import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/calendar.dart';
import '../../domain/wording.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';

/// Three months as dots, for the workouts card on Home, each with its name.
/// A day with more than one of them has a thin ring around its dot. Screen
/// readers also get the count: the number of entries of [workoutDays] in
/// the month, so two workouts of one day count twice when their times differ.
class DotMonths extends StatelessWidget {
  const DotMonths({
    required this.today,
    required this.workoutDays,
    this.goldDay,
    super.key,
  });
  final DateTime today;
  final Set<DateTime> workoutDays;

  /// A trained day that glows gold (CO7).
  final DateTime? goldDay;

  List<DateTime> get _months => [
    for (var back = 2; back >= 0; back--)
      DateTime(today.year, today.month - back),
  ];

  int _count(DateTime month) => workoutDays
      .where((d) => d.year == month.year && d.month == month.month)
      .length;

  /// The days of [month] with more than one workout.
  Set<int> _doubled(DateTime month) {
    final seen = <int>{};
    return {
      for (final d in workoutDays)
        if (d.year == month.year && d.month == month.month && !seen.add(d.day))
          d.day,
    };
  }

  // The short month, as the wording writes it in a date.
  static String _name(DateTime month) =>
      dayText(month, DateTime(month.year, 12, 31)).split(' ').last;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: [
      for (final month in _months)
        '${_name(month)}, ${countText(_count(month), 'workout')}',
    ].join(', '),
    excludeSemantics: true,
    child: Row(
      spacing: 22,
      children: [
        for (final month in _months) Expanded(child: _month(context, month)),
      ],
    ),
  );

  Widget _month(BuildContext context, DateTime month) {
    final z = context.z;
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: Align(
            alignment: Alignment.centerLeft,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                _name(month),
                style: ZText.small.copyWith(color: z.onNightSoft),
              ),
            ),
          ),
        ),
        RepaintBoundary(
          child: CustomPaint(
            painter: _DotsPainter(
              accent: z.accent,
              gold: z.goldMark,
              tones: context.art.chart,
              goldDay:
                  goldDay?.year == month.year && goldDay?.month == month.month
                  ? goldDay?.day
                  : null,
              month: month,
              today: DateTime(today.year, today.month, today.day),
              trained: {
                for (final d in workoutDays)
                  if (d.year == month.year && d.month == month.month) d.day,
              },
              doubled: _doubled(month),
            ),
            // Six weeks, so that all months are equally high.
            child: const SizedBox(height: 90, width: double.infinity),
          ),
        ),
      ],
    );
  }
}

class _DotsPainter extends CustomPainter {
  _DotsPainter({
    required this.month,
    required this.today,
    required this.trained,
    required this.doubled,
    required this.accent,
    required this.gold,
    required this.goldDay,
    required this.tones,
  });
  final ChartTones tones;
  final DateTime month;
  final DateTime today;
  final Set<int> trained;
  final Set<int> doubled;
  final Color accent;
  final Color gold;
  final int? goldDay;

  /// A soft round light, as far out as a shadow of this blur and spread.
  void _light(
    Canvas canvas,
    Offset at,
    Color color,
    double blur,
    double spread,
  ) => canvas.drawCircle(
    at,
    4 + spread,
    Paint()
      ..color = color
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur / 2),
  );

  void _dot(Canvas canvas, Offset at, double radius, Color color) =>
      canvas.drawCircle(at, radius, Paint()..color = color);

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / 7;
    final lead = month.weekday - DateTime.monday;
    final length = DateTime(month.year, month.month + 1, 0).day;
    for (var day = 1; day <= length; day++) {
      final slot = lead + day - 1;
      final at = Offset((slot % 7 + 0.5) * cell, (slot ~/ 7 + 0.5) * 15);
      final age = daysBetween(DateTime(month.year, month.month, day), today);
      if (day == goldDay) {
        _light(canvas, at, gold.withValues(alpha: 0.45), 14, 5);
        _light(canvas, at, gold.withValues(alpha: 0.85), 4, 1.5);
        _dot(canvas, at, 5.5, gold);
      } else if (age == 0) {
        _light(canvas, at, ChartPalette.todayHalo, 18, 6);
        _light(canvas, at, ChartPalette.todayGlow, 5, 1);
        _dot(canvas, at, 4, accent);
      } else if (trained.contains(day)) {
        _light(canvas, at, ChartPalette.dotHalo, 14, 4);
        _light(canvas, at, ChartPalette.dotGlow, 4, 1);
        _dot(canvas, at, 4, ChartPalette.dotOn);
      } else {
        _dot(canvas, at, 3, age < 0 ? tones.dotAhead : tones.dotOff);
      }
      if (doubled.contains(day)) {
        canvas.drawCircle(
          at,
          // Outside the gold dot, which is larger.
          day == goldDay ? 8 : 6.5,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2
            ..color = ChartPalette.dotOn,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_DotsPainter old) =>
      month != old.month ||
      today != old.today ||
      accent != old.accent ||
      gold != old.gold ||
      goldDay != old.goldDay ||
      tones != old.tones ||
      !setEquals(trained, old.trained) ||
      !setEquals(doubled, old.doubled);
}
