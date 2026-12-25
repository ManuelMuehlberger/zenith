import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/routes.dart';
import '../../domain/stores.dart';
import '../../ui/controls.dart';
import '../../ui/surfaces.dart';
import '../../ui/text_scale.dart';
import 'calendar_month_card.dart';
import 'history_data.dart';
import 'list_month_card.dart';
import 'overview_card.dart';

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

  List<Widget> _months(HistoryData data) => switch (_view) {
    _View.calendar => [
      for (final month in data.months)
        CalendarMonthCard(month, today: data.today, onWorkout: _workout),
    ],
    _View.list => [
      for (final month in data.months)
        // Without any workout the running month says so.
        if (month.workouts.isNotEmpty || data.report == null)
          ListMonthCard(month, today: data.today, onWorkout: _workout),
    ],
  };

  @override
  Widget build(BuildContext context) {
    final data = _data ??= HistoryData.read(_stores!);
    // Beside the title large text has no room.
    final below = hasLargeText(context);
    return ZPage(
      header: ZHeader(
        title: 'History',
        trailing: below ? null : _segments(hug: true),
      ),
      children: [
        if (below) _segments(hug: false),
        if (data.report case final report?)
          OverviewCard(
            report,
            onTap: () => unawaited(Routes.workoutTime(context)),
          ),
        ..._months(data),
      ],
    );
  }
}
