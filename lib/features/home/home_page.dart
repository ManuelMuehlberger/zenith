import 'dart:async';

import 'package:logging/logging.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/routes.dart';
import '../../app/start_workout.dart';
import '../../domain/plan.dart';
import '../../domain/stores.dart';
import '../../ui/first_workout.dart';
import '../../ui/surfaces.dart';
import 'deck_card.dart';
import 'greeting_header.dart';
import 'home_data.dart';
import 'home_deck.dart';
import 'insight_tiles.dart';
import 'month_card.dart';
import 'plan_hold_sheet.dart';
import 'workout_deck.dart';
import 'workouts_card.dart';

/// What to train today, and what was trained.
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _logger = Logger('HomePage');
  late final AppLifecycleListener _lifecycle;
  AppStores? _stores;
  Listenable? _sources;

  /// Null until read, and again after a store changed.
  HomeData? _data;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _newDay);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final stores = AppScope.of(context);
    if (stores == _stores) return;
    _sources?.removeListener(_changed);
    _stores = stores;
    _data = null;
    _sources = Listenable.merge([
      stores.profile,
      stores.plans,
      stores.history,
      stores.session,
      stores.insights,
    ])..addListener(_changed);
  }

  /// Several stores may report one change, the page reads once.
  void _changed() => setState(() => _data = null);

  /// The app may have slept over midnight.
  void _newDay() {
    final read = _data?.today;
    final now = _stores!.now();
    if (read != null && read != DateTime(now.year, now.month, now.day)) {
      _changed();
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _sources?.removeListener(_changed);
    super.dispose();
  }

  Future<void> _start(WorkoutPlan? plan) async {
    try {
      await startWorkout(context, plan: plan);
    } catch (error, stackTrace) {
      _logger.severe("Couldn't start the workout", error, stackTrace);
      if (mounted) showZNote(context, "Couldn't start the workout");
    }
  }

  /// Deletes at once, as the workout page does, and offers Undo (NT2).
  Future<void> _delete(WorkoutPlan plan) async {
    final Undo undo;
    try {
      undo = await _stores!.plans.deletePlan(plan.id);
    } catch (error, stackTrace) {
      _logger.severe("Couldn't delete the workout", error, stackTrace);
      if (mounted) showZNote(context, "Couldn't delete the workout");
      return;
    }
    if (!mounted) return;
    showZNote(
      context,
      '${plan.name.isEmpty ? 'Workout' : plan.name} deleted',
      onUndo: () => unawaited(_takeBack(undo)),
    );
  }

  Future<void> _takeBack(Undo undo) async {
    try {
      await undo();
    } catch (error, stackTrace) {
      _logger.severe("Couldn't undo", error, stackTrace);
      if (mounted) showZNote(context, "Couldn't undo");
    }
  }

  PlanActions? _held(WorkoutPlan? plan) => plan == null
      ? null
      : (
          edit: () => unawaited(Routes.plan(context, plan.id)),
          delete: () => unawaited(_delete(plan)),
        );

  void _openWorkout(String id) => unawaited(Routes.pastWorkout(context, id));

  void _openHistory() => unawaited(Routes.history(context));

  Widget _card(DeckWorkout workout) => DeckCard(
    workout: workout,
    held: _held(workout.plan),
    now: _stores!.now,
    onOpen: () => switch (workout.action) {
      DeckAction.start => unawaited(Routes.plan(context, workout.plan!.id)),
      DeckAction.resume => unawaited(Routes.runningWorkout(context)),
      DeckAction.past => _openWorkout(workout.pastId!),
      DeckAction.week => _openHistory(),
    },
    onAction: () => switch (workout.action) {
      DeckAction.start => unawaited(_start(workout.plan)),
      DeckAction.resume => unawaited(Routes.runningWorkout(context)),
      DeckAction.past => _openWorkout(workout.pastId!),
      DeckAction.week => _openHistory(),
    },
  );

  @override
  Widget build(BuildContext context) {
    final data = _data ??= HomeData.read(_stores!);
    final volume = data.volume;
    return ZPage(
      inTab: true,
      header: GreetingHeader(
        greeting: data.greeting,
        weekText: data.weekText,
        initial: data.initial,
        gold: data.year != null,
        onProfile: () => unawaited(Routes.profile(context)),
      ),
      children: [
        if (!data.hasPlans && data.deck.isEmpty)
          FirstWorkoutCard(
            plans: _stores!.plans,
            onCreate: () => unawaited(Routes.plan(context, null)),
          )
        else
          WorkoutDeck(
            front: data.deck.firstOrNull?.identity,
            cards: [for (final workout in data.deck) _card(workout)],
            last: EmptyWorkoutCard(onTap: () => unawaited(_start(null))),
          ),
        if (volume != null)
          InsightTiles(
            volume: volume,
            shape: data.figure,
            award: data.award,
            onVolume: () => unawaited(Routes.volume(context)),
            onAward: () => unawaited(Routes.achievements(context)),
          ),
        if (data.hasOlderMonths)
          WorkoutsCard(
            key: const ValueKey('workouts'),
            today: data.today,
            history: data.history,
            goldDay: data.goldDay,
            onWorkout: _openWorkout,
            onHistory: _openHistory,
          )
        else
          MonthCard(
            today: data.today,
            history: data.history,
            goldDay: data.goldDay,
            onWorkout: _openWorkout,
            onHistory: _openHistory,
          ),
      ],
    );
  }
}
