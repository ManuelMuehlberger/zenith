import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../domain/breaks.dart';
import '../../domain/calculations_gold.dart';
import '../../domain/history.dart';
import '../../domain/insights.dart';
import '../../domain/profile.dart';
import '../../domain/stores.dart';
import '../../domain/wording.dart';
import '../../ui/surfaces.dart';
import 'progress_axis.dart';
import 'progress_hero.dart';
import 'progress_rows.dart';

/// Every time of one workout, one of them chosen.
class WorkoutProgressPage extends StatefulWidget {
  const WorkoutProgressPage({required this.planId, this.workoutId, super.key});
  final String planId;

  /// The time to open on. Null means the latest.
  final String? workoutId;

  @override
  State<WorkoutProgressPage> createState() => _WorkoutProgressPageState();
}

class _WorkoutProgressPageState extends State<WorkoutProgressPage> {
  /// By id, so that it stays when other times are added or deleted.
  late String? _chosen = widget.workoutId;

  /// The first shown time, null until it was moved.
  int? _first;

  @override
  Widget build(BuildContext context) {
    final stores = AppScope.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([stores.insights, stores.profile]),
      builder: (context, _) => _page(stores),
    );
  }

  Widget _page(AppStores stores) {
    final progress = stores.insights.workoutProgress(widget.planId);
    if (progress == null) {
      return const ZPage(header: ZHeader(), children: []);
    }
    final unit = stores.profile.profile?.unit ?? WeightUnit.kg;
    final today = stores.now();
    final times = progress.times;
    var chosen = times.indexWhere((time) => time.id == _chosen);
    if (chosen < 0) chosen = times.length - 1;
    final axis = ProgressAxis.around(
      total: times.length,
      chosen: chosen,
      wanted: _first,
      breaks: breaksIn([
        for (final time in times) time.startedAt,
      ], today).map((gap) => gap.after),
    );
    void choose(int index) => setState(() {
      _first = axis.first;
      _chosen = times[index].id;
    });
    return ZPage(
      header: ZHeader(title: progress.name, small: true),
      children: [
        ProgressHero(
          progress: progress,
          axis: axis,
          chosen: chosen,
          unit: unit,
          today: today,
          milestone: _milestone(stores, times[chosen]),
          onChosen: choose,
          onPage: (by) => _turn(progress, axis, by),
        ),
        ProgressRows(
          progress: progress,
          axis: axis,
          chosen: chosen,
          unit: unit,
          today: today,
          onChosen: choose,
        ),
      ],
    );
  }

  /// `50th time`, when [time] is every 50th of this workout (CO7).
  String? _milestone(AppStores stores, PastWorkout time) {
    final moment = goldMomentsOf(
      stores.insights.goldMoments(),
      time,
    ).where((m) => m.kind == GoldKind.planTimes).firstOrNull;
    return moment == null ? null : '${numberText(moment.number!)}th time';
  }

  /// Shows the times before or after the shown ones, and chooses the newest of
  /// them.
  void _turn(WorkoutProgress progress, ProgressAxis axis, int by) {
    final first = (axis.first + by * axis.count).clamp(
      0,
      axis.total - axis.count,
    );
    setState(() {
      _first = first;
      _chosen = progress.times[first + axis.count - 1].id;
    });
  }
}
