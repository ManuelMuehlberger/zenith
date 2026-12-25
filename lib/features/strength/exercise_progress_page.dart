import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/app_state.dart';
import '../../app/routes.dart';
import '../../domain/insights.dart';
import '../../domain/profile.dart';
import '../../domain/stores.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/surfaces.dart';
import 'exercise_header.dart';
import 'exercise_hero.dart';
import 'exercise_measure.dart';
import 'exercise_sessions.dart';
import 'lift_sheet.dart';

/// One exercise over all its workouts.
class ExerciseProgressPage extends StatefulWidget {
  const ExerciseProgressPage({required this.id, super.key});

  /// The exercise to open with.
  final String id;

  @override
  State<ExerciseProgressPage> createState() => _ExerciseProgressPageState();
}

class _ExerciseProgressPageState extends State<ExerciseProgressPage> {
  late var _id = widget.id;
  int? _day;

  /// Where the last touch outside the card began.
  Offset? _down;
  ValueNotifier<Timeframe>? _timeframe;

  /// A day picked in one timeframe is let go in another.
  void _forgetDay() => setState(() => _day = null);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final timeframe = AppState.of(context).timeframe;
    if (timeframe == _timeframe) return;
    _timeframe?.removeListener(_forgetDay);
    _timeframe = timeframe..addListener(_forgetDay);
  }

  @override
  void dispose() {
    _timeframe?.removeListener(_forgetDay);
    super.dispose();
  }

  Future<void> _choose(AppStores stores, WeightUnit unit) async {
    final id = await chooseLift(
      context,
      exercises: inTrainingOrder(
        stores.insights.strength(_timeframe!.value).exercises,
        stores.history.workouts,
      ),
      unit: unit,
    );
    if (id == null || !mounted) return;
    setState(() {
      _id = id;
      _day = null;
    });
  }

  /// Leads to the muscles and the steps.
  Widget _steps(BuildContext context) => ZCard(
    padding: const EdgeInsets.symmetric(
      horizontal: ZSize.cardPadding,
      vertical: 4,
    ),
    child: ZRow(
      title: 'How to do it',
      arrow: true,
      divider: false,
      onTap: () => unawaited(Routes.exerciseInfo(context, _id)),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final stores = AppScope.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([
        _timeframe,
        stores.insights,
        stores.profile,
      ]),
      builder: (context, _) => _page(stores),
    );
  }

  /// A tap outside the card lets the picked day go. A scroll does not.
  Widget _releasing(Widget card) => TapRegion(
    onTapOutside: (event) => _down = event.position,
    onTapUpOutside: (event) {
      final down = _down;
      if (_day == null || down == null) return;
      if ((event.position - down).distance < kTouchSlop) _forgetDay();
    },
    child: card,
  );

  Widget _page(AppStores stores) {
    final frame = _timeframe!.value;
    final unit = stores.profile.profile?.unit ?? WeightUnit.kg;
    final report = stores.insights.exercise(_id, frame);
    final today = stores.now();
    // A workout deleted elsewhere takes its step with it.
    final charted = ExerciseMeasure.of(
      report,
      frame,
      today,
    ).charted(report.sessions, frame, today);
    final day = (_day ?? 0) < charted.length ? _day : null;
    return ZPage(
      header: ExerciseHeader(
        name: report.exercise.name,
        frame: frame,
        onChoose: () => unawaited(_choose(stores, unit)),
        onFrame: (chosen) => _timeframe!.value = chosen,
      ),
      children: [
        _releasing(
          ExerciseHero(
            report: report,
            frame: frame,
            unit: unit,
            today: today,
            selected: day,
            onSelected: (index) => setState(() => _day = index),
          ),
        ),
        if (report.sessions.isNotEmpty)
          ExerciseSessions(
            sessions: report.sessions,
            unit: unit,
            today: today,
            equipment: report.exercise.equipment,
          ),
        // A deleted exercise has no page of its own anymore.
        if (stores.exercises.byId(_id) != null) _steps(context),
      ],
    );
  }
}
