import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/app_state.dart';
import '../../domain/insights.dart';
import '../../domain/lifted_report.dart';
import '../../domain/profile.dart';
import '../../domain/stores.dart';
import '../../ui/navigation.dart';
import '../../ui/surfaces.dart';
import 'lifted_card.dart';
import 'lifted_list.dart';

/// All the weight that was lifted: how it splits up, or how it went.
class WeightLiftedPage extends StatefulWidget {
  const WeightLiftedPage({super.key});

  @override
  State<WeightLiftedPage> createState() => _WeightLiftedPageState();
}

class _WeightLiftedPageState extends State<WeightLiftedPage> {
  AppStores? _stores;

  /// Read once for each timeframe, null after a change of the history.
  LiftedReport? _report;

  void _forget() => _report = null;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final stores = AppScope.of(context);
    if (stores == _stores) return;
    _stores?.history.removeListener(_forget);
    _stores = stores;
    stores.history.addListener(_forget);
    _forget();
  }

  @override
  void dispose() {
    _stores?.history.removeListener(_forget);
    super.dispose();
  }

  LiftedReport _read(AppStores stores, Timeframe frame) {
    final now = stores.now();
    final known = _report;
    if (known != null &&
        known.frame == frame &&
        DateUtils.isSameDay(known.today, now)) {
      return known;
    }
    return _report = liftedReport(
      stores.history.workouts,
      today: now,
      frame: frame,
    );
  }

  @override
  Widget build(BuildContext context) {
    final stores = _stores!;
    final timeframe = AppState.of(context).timeframe;
    return ListenableBuilder(
      listenable: Listenable.merge([timeframe, stores.history, stores.profile]),
      builder: (context, _) {
        final report = _read(stores, timeframe.value);
        final unit = stores.profile.profile?.unit ?? WeightUnit.kg;
        return ZPage(
          header: ZHeader(
            title: 'Weight lifted',
            trailing: ZTimeframeButton(
              value: timeframe.value,
              onChanged: (chosen) => timeframe.value = chosen,
            ),
          ),
          children: [
            LiftedCard(report: report, unit: unit),
            if (report.exercises.isNotEmpty)
              LiftedList(exercises: report.exercises, unit: unit),
          ],
        );
      },
    );
  }
}
