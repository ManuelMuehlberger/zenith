import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/app_state.dart';
import '../../app/routes.dart';
import '../../domain/insights.dart';
import '../../domain/stores.dart';
import '../../ui/navigation.dart';
import '../../ui/surfaces.dart';
import 'all_tiles.dart';
import 'card_entrance.dart';
import 'empty_cards.dart';
import 'insight_card.dart';
import 'insights_data.dart';
import 'mood_card.dart';
import 'strength_all_card.dart';
import 'strength_cards.dart';
import 'sun_card.dart';
import 'volume_cards.dart';
import 'weight_cards.dart';
import 'weight_lifted_card.dart';
import 'workout_cards.dart';

/// The third tab: workouts, volume, strength and body weight at a glance.
class InsightsPage extends StatefulWidget {
  const InsightsPage({super.key});

  @override
  State<InsightsPage> createState() => _InsightsPageState();
}

class _InsightsPageState extends State<InsightsPage> {
  AppStores? _stores;
  AppState? _app;
  Listenable? _sources;

  /// Null after a change, until the next build reads it again. So several
  /// notices of one change cost one read.
  InsightsData? _data;

  /// Counts the new timeframes, which let the cards move in.
  var _round = 0;

  void _forget() => setState(() => _data = null);

  void _newTimeframe() => setState(() {
    _data = null;
    _round++;
  });

  /// The app can stay open over midnight without any store changing.
  void _checkDay() {
    final read = _data?.today;
    if (read == null) return;
    if (!DateUtils.isSameDay(read, _stores!.now())) _forget();
  }

  void _detach() {
    _sources?.removeListener(_forget);
    _app?.timeframe.removeListener(_newTimeframe);
    _app?.tab.removeListener(_checkDay);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final stores = AppScope.of(context);
    final app = AppState.of(context);
    if (stores == _stores && app == _app) return;
    _detach();
    _stores = stores;
    _app = app;
    _data = null;
    _sources = Listenable.merge([
      stores.insights,
      stores.history,
      stores.profile,
    ])..addListener(_forget);
    app.timeframe.addListener(_newTimeframe);
    app.tab.addListener(_checkDay);
  }

  @override
  void dispose() {
    _detach();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final data = _data ??= InsightsData.read(_stores!, _app!.timeframe.value);
    final cards = !data.hasHistory
        ? _empty(data)
        : switch (data.frame) {
            Timeframe.days7 => _week(data),
            Timeframe.weeks4 => _weeks(data),
            Timeframe.months6 => _months(data),
            Timeframe.all => _all(data),
          };
    return ZPage(
      inTab: true,
      header: ZHeader(
        title: 'Insights',
        back: false,
        trailing: !data.hasHistory
            ? null
            : ZTimeframeButton(
                // Without a full week there are no longer spans to compare.
                choices: data.firstWeek
                    ? const [Timeframe.days7, Timeframe.all]
                    : Timeframe.values,
                value: data.frame,
                onChanged: (frame) => _app!.timeframe.value = frame,
              ),
      ),
      children: [
        for (final (index, card) in cards.indexed)
          CardEntrance(round: _round, index: index, child: card),
      ],
    );
  }

  void _volume() => unawaited(Routes.volume(context));
  void _strength() => unawaited(Routes.strength(context));
  void _strengthCard() => unawaited(Routes.strengthCard(context));
  void _moodCard() => unawaited(Routes.moodCard(context));
  void _weight() => unawaited(Routes.bodyWeight(context));
  void _weightLifted() => unawaited(Routes.weightLifted(context));
  void _history() => unawaited(Routes.history(context));
  void _workout(String id) => unawaited(Routes.pastWorkout(context, id));

  List<Widget> _empty(InsightsData data) => [
    const EmptyWorkoutsCard(),
    const TilePair(EmptyVolumeCard(), EmptyStrengthCard()),
    WeightRow(data: data, onTap: _weight),
  ];

  List<Widget> _week(InsightsData data) => [
    WeekWorkoutsCard(data: data, onHistory: _history, onWorkout: _workout),
    ?WeightLiftedCard.of(data, _weightLifted),
    TilePair(
      VolumeTile(data: data, onTap: _volume),
      StrengthTile(data: data, onTap: _strength),
    ),
    if (data.weight.latestKg == null)
      WeightRow(data: data, onTap: _weight)
    else
      WeightCard(data: data, onTap: _weight),
  ];

  List<Widget> _weeks(InsightsData data) => [
    VolumeWeeksCard(data: data, onTap: _volume),
    CalendarCard(data: data, onHistory: _history, onWorkout: _workout),
    ?WeightLiftedCard.of(data, _weightLifted),
    TilePair(
      StrengthTile(data: data, onTap: _strength),
      WeightTile(data: data, onTap: _weight),
    ),
  ];

  List<Widget> _all(InsightsData data) => [
    SunCard(report: data.lifetime!, unit: data.unit),
    // Without any weights there is no strength to show.
    if (data.strength.exercises.isNotEmpty)
      StrengthAllCard(data: data, onTap: _strengthCard),
    TilePair(
      VolumeAllTile(data: data, onTap: _volume),
      WeightTile(data: data, onTap: _weight),
    ),
    if (data.moods.isNotEmpty)
      MoodCard(
        moods: data.moods,
        first: data.firstWorkout!,
        today: data.today,
        onTap: _moodCard,
      ),
  ];

  List<Widget> _months(InsightsData data) => [
    StrengthMonthsCard(data: data, onTap: _strength),
    VolumeMonthsCard(data: data, onTap: _volume),
    ?WeightLiftedCard.of(data, _weightLifted),
    TilePair(
      WorkoutsTile(data: data, onTap: _history),
      WeightTile(data: data, onTap: _weight),
    ),
  ];
}
