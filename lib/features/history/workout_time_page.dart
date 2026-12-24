import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../domain/stores.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/charts.dart';
import '../../ui/controls.dart';
import '../../ui/surfaces.dart';
import '../../ui/training.dart';
import 'history_texts.dart';
import 'workout_time_data.dart';

/// The minutes of the dial: one round is an hour.
const _round = 60;

/// How long workouts take, by week and by name.
class WorkoutTimePage extends StatefulWidget {
  const WorkoutTimePage({super.key});

  @override
  State<WorkoutTimePage> createState() => _WorkoutTimePageState();
}

class _WorkoutTimePageState extends State<WorkoutTimePage> {
  AppStores? _stores;
  Listenable? _sources;
  WorkoutTimeData? _data;

  /// The week picked in the bars. Null is all of them.
  int? _week;

  void _forget() => setState(() => _data = null);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final stores = AppScope.of(context);
    if (stores == _stores) return;
    _sources?.removeListener(_forget);
    _stores = stores;
    _data = null;
    _sources = Listenable.merge([stores.history, stores.insights])
      ..addListener(_forget);
  }

  @override
  void dispose() {
    _sources?.removeListener(_forget);
    super.dispose();
  }

  String _weekName(WorkoutTimeData data, int week) =>
      week == data.mondays.length - 1
      ? 'This week'
      : weekSpanText(data.mondays[week], data.today);

  String _weekTotal(WorkoutTimeData data, int? week) {
    final report = data.report;
    final count = week == null
        ? report.recentWorkouts
        : data.workoutsByWeek[week];
    final minutes = week == null
        ? report.recentMinutes
        : report.minutesByWeek[week];
    return '${countText(count, 'workout')}, ${hoursText(minutes)}';
  }

  Widget _chart(WorkoutTimeData data) {
    final edge = ZText.tiny.copyWith(color: context.z.inkSoft);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        ZBars(
          height: 96,
          values: [
            for (final minutes in data.report.minutesByWeek) minutes.toDouble(),
          ],
          selected: _week,
          onSelected: (week) => setState(() => _week = week),
          describe: (week) =>
              '${_weekName(data, week)}, ${_weekTotal(data, week)}',
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(dateText(data.mondays.first, data.today), style: edge),
            Text('Now', style: edge),
          ],
        ),
      ],
    );
  }

  Widget _caption(WorkoutTimeData data) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 48),
    child: Row(
      spacing: 8,
      children: [
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _week == null ? 'Last 3 months' : _weekName(data, _week!),
                style: ZText.label,
              ),
              Text(
                _weekTotal(data, _week),
                style: ZText.small.copyWith(color: context.z.inkSoft),
              ),
            ],
          ),
        ),
        if (_week != null)
          ZSmallButton(
            '3 months',
            onPressed: () => setState(() => _week = null),
          ),
      ],
    ),
  );

  Widget _names(Map<String, int> averages) => ZCard(
    padding: const EdgeInsets.fromLTRB(18, 0, 18, 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, MapEntry(:key, :value)) in averages.entries.indexed)
          Padding(
            padding: EdgeInsets.only(top: index == 0 ? 0 : 1),
            child: MergeSemantics(
              child: ZRow(
                title: key,
                value: hoursText(value),
                divider: index < averages.length - 1,
              ),
            ),
          ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final data = _data ??= WorkoutTimeData.read(_stores!);
    final average = data.averageMinutes(_week);
    return ZPage(
      header: const ZHeader(title: 'Workout time'),
      children: [
        ZCard(
          padding: const EdgeInsets.fromLTRB(18, 22, 18, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 14,
            children: [
              TickDial(
                share: average / _round,
                value: '$average',
                caption: 'min average',
              ),
              _caption(data),
              _chart(data),
            ],
          ),
        ),
        if (data.report.averageByName.isNotEmpty)
          _names(data.report.averageByName),
      ],
    );
  }
}
