import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/routes.dart';
import '../../domain/stores.dart';
import '../../domain/workout_groups.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/surfaces.dart';
import '../../ui/text_scale.dart';
import 'calendar_month_card.dart';
import 'history_data.dart';
import 'list_month_card.dart';
import 'overview_card.dart';
import 'workout_filter.dart';

enum _View { calendar, list }

/// Every done workout, as a calendar or a list, newest month first.
class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  AppStores? _stores;
  Listenable? _sources;

  /// Null after a change, until the next build reads it again.
  HistoryData? _data;
  var _view = _View.calendar;

  /// A time of the one workout that is shown, null for all. Forgotten with
  /// the page.
  String? _only;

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

  void _workout(String id) => unawaited(Routes.pastWorkout(context, id));

  Widget _segments({required bool hug}) => ZSegments<_View>(
    choices: const [
      ZChoice(_View.calendar, 'Calendar'),
      ZChoice(_View.list, 'List'),
    ],
    selected: _view,
    onChanged: (view) => setState(() => _view = view),
    onPage: true,
    hug: hug,
    labelPadding: 15,
  );

  List<Widget> _months(HistoryData data, WorkoutGroup? only) => switch (_view) {
    _View.calendar => [
      for (final month in data.months)
        CalendarMonthCard(
          month,
          today: data.today,
          onWorkout: _workout,
          only: only?.ids,
        ),
    ],
    _View.list => [
      for (final month in only == null ? data.months : data.monthsOf(only))
        // Without any workout the running month says so.
        if (month.workouts.isNotEmpty || data.report == null)
          ListMonthCard(month, today: data.today, onWorkout: _workout),
    ],
  };

  /// The covers to choose from, and what is chosen. Not with one workout only,
  /// as there is nothing to choose then.
  List<Widget> _filter(HistoryData data, WorkoutGroup? only) => [
    if (data.groups.length > 1)
      WorkoutFilter(
        groups: data.groups,
        chosen: only,
        onChosen: (group) => setState(() => _only = group?.latest.id),
      ),
    if (only != null)
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Semantics(
          liveRegion: true,
          child: Text(timesOfText(only), style: ZText.label),
        ),
      ),
  ];

  @override
  Widget build(BuildContext context) {
    final data = _data ??= HistoryData.read(_stores!);
    // Beside the title large text has no room.
    final below = hasLargeText(context);
    final only = data.groups.length > 1 ? data.groupOf(_only) : null;
    return ZPage(
      header: ZHeader(
        title: 'History',
        trailing: below ? null : _segments(hug: true),
      ),
      children: [
        if (below) _segments(hug: false),
        ..._filter(data, only),
        if (data.report case final report?)
          OverviewCard(
            report,
            onTap: () => unawaited(Routes.workoutTime(context)),
          ),
        ..._months(data, only),
      ],
    );
  }
}
