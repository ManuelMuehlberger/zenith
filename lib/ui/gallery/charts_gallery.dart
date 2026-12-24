import 'package:material_ui/material_ui.dart';

import '../../domain/insights.dart';
import '../../theme/zenith_tokens.dart';
import '../charts.dart';

/// Every state of the components in charts.dart.
class ChartsGallery extends StatefulWidget {
  const ChartsGallery({super.key});

  @override
  State<ChartsGallery> createState() => _ChartsGalleryState();
}

class _ChartsGalleryState extends State<ChartsGallery> {
  int? _bar;
  int? _point;

  static final _today = DateTime(2026, 12, 22);
  static const _weeks = <double>[8, 12, 0, 20, 16, 24];

  static List<StrengthPoint> _curve(List<double> percents) => [
    for (final (index, percent) in percents.indexed)
      StrengthPoint(
        date: DateTime(2026, 12, 22 - (percents.length - 1 - index) * 14),
        percent: percent,
      ),
  ];

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 10,
    children: [
      ..._bars(context),
      ..._lines(context),
      const UsualGauge(value: 12, max: 20, usual: UsualRange(8, 14)),
      const UsualGauge(value: 0, max: 20),
      _calendar(context, onDark: false),
      ColoredBox(
        color: context.z.training,
        child: Column(
          spacing: 10,
          children: [
            _calendar(context, onDark: true),
            DotMonths(
              today: _today,
              workoutDays: {
                DateTime(2026, 10, 5),
                DateTime(2026, 11, 3),
                DateTime(2026, 12, 16),
              },
            ),
          ],
        ),
      ),
      const GoalDiscs(done: 2, goal: 3),
      const GoalDiscs(done: 4, goal: 3, landing: 3),
      _medals(),
    ],
  );

  List<Widget> _bars(BuildContext context) => [
    ZBars(
      values: _weeks,
      selected: _bar,
      highlighted: const {5},
      usual: const UsualRange(12, 18),
      onSelected: (index) => setState(() => _bar = index),
      describe: (index) => 'Week ${index + 1}',
    ),
    ColoredBox(
      color: context.z.accent,
      child: ZBars(
        values: const [50, 50, 50],
        highlighted: const {2},
        onOrange: true,
        describe: (index) => 'Workout ${index + 1}',
      ),
    ),
    // Columns, with a usual amount above all of them.
    ZBars(
      values: const [22, 32, 0, 28],
      highlighted: const {3},
      usual: const UsualRange(40, 48),
      inside: const ['22', '32', '0', '28'],
      below: const ['1 Dec', '8 Dec', '15 Dec', 'Today'],
      describe: (index) => 'Week ${index + 1}',
    ),
    ZBars(values: const [0, 0, 0], describe: (index) => 'No sets'),
    ZBars(values: const [], describe: (index) => ''),
  ];

  List<Widget> _lines(BuildContext context) => [
    ZLine(
      points: _curve(const [0, 6, 14, 22, 31]),
      others: [
        _curve(const [0, 2, 9, 12, 18]),
      ],
      highlightFrom: DateTime(2026, 11, 24),
      until: _today,
      selected: _point,
      onSelected: (index) => setState(() => _point = index),
      describe: (index) => 'Point ${index + 1}',
      semanticLabel: 'Strength, up 31 percent',
    ),
    ColoredBox(
      color: context.z.training,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: ZLine(
          points: _curve(const [0, 3, 4, 9, 13]),
          highlightFrom: _today,
          height: 60,
          axes: false,
          onDark: true,
          semanticLabel: 'Strength, up 13 percent',
        ),
      ),
    ),
    ZLine(
      points: _curve(const [0]),
      highlightFrom: _today,
      height: 40,
      axes: false,
      semanticLabel: 'One workout',
    ),
  ];

  Widget _calendar(BuildContext context, {required bool onDark}) => ZCalendar(
    from: DateTime(2026, 12),
    to: DateTime(2026, 12, 31),
    today: _today,
    onDark: onDark,
    days: [
      ZCalendarDay(
        date: DateTime(2026, 12, 16),
        cover: ColoredBox(
          color: context.z.accent,
          child: const SizedBox.square(dimension: 40),
        ),
        label: 'Push day, Wed 16 Dec',
      ),
    ],
    onTap: (_) {},
  );

  Widget _medals() => const Wrap(
    spacing: 10,
    runSpacing: 10,
    children: [
      Medal(value: '70', unit: 'kg', kind: MedalKind.record, size: 104),
      Medal(value: '3', unit: 'weeks', kind: MedalKind.weeks, size: 104),
      Medal(value: '50', unit: 'workouts', kind: MedalKind.workouts, size: 104),
      Medal(
        value: '100',
        unit: 'workouts',
        kind: MedalKind.workouts,
        size: 104,
        progress: 0.5,
      ),
      Medal(
        value: '70',
        unit: 'kg',
        kind: MedalKind.record,
        size: 208,
        turn: -28,
        turnable: true,
      ),
    ],
  );
}
