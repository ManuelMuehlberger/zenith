import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/app_state.dart';
import '../../app/card_route.dart';
import '../../app/routes.dart';
import '../../domain/insights.dart';
import '../../domain/muscle.dart';
import '../../domain/profile.dart';
import '../../domain/stores.dart';
import '../../domain/strength_rings.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/navigation.dart';
import '../../ui/surfaces.dart';
import 'rings_card.dart';
import 'rings_list.dart';
import 'strength_controller.dart';
import 'strength_list.dart';
import 'waves_card.dart';

/// How much stronger: all exercises, one muscle or one exercise.
class StrengthPage extends StatefulWidget {
  const StrengthPage({this.muscle, super.key});

  /// The filter to open with.
  final Muscle? muscle;

  @override
  State<StrengthPage> createState() => _StrengthPageState();
}

class _StrengthPageState extends State<StrengthPage> {
  late final _controller = StrengthController(muscle: widget.muscle);
  final _scroll = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stores = AppScope.of(context);
    final timeframe = AppState.of(context).timeframe;
    return ListenableBuilder(
      listenable: Listenable.merge([
        _controller,
        timeframe,
        stores.insights,
        stores.profile,
      ]),
      builder: (context, _) => _page(stores, timeframe),
    );
  }

  /// A row picks its wave and goes to the card at the top. The list is lazy,
  /// so the card may not be built any more.
  void _pick(String id) {
    _controller.toggleExercise(id);
    if (!_scroll.hasClients) return;
    if (ZMotion.calm(context)) {
      _scroll.jumpTo(0);
      return;
    }
    unawaited(
      _scroll.animateTo(0, duration: ZMotion.card, curve: ZMotion.settle),
    );
  }

  Widget _page(AppStores stores, ValueNotifier<Timeframe> timeframe) {
    final report = stores.insights.strength(timeframe.value);
    // Without any weight 7 days has only its words, as the others have.
    final rings =
        timeframe.value == Timeframe.days7 && report.exercises.isNotEmpty;
    final unit = stores.profile.profile?.unit ?? WeightUnit.kg;
    final muscle = _controller.muscle;
    final listed = [
      for (final e in report.exercises)
        if (muscle == null || e.exercise.main == muscle) e,
    ];
    final picked = _controller.picked;
    return ZPage(
      controller: _scroll,
      header: ZHeader(
        title: 'Strength',
        trailing: ZTimeframeButton(
          value: timeframe.value,
          onChanged: (frame) => timeframe.value = frame,
        ),
      ),
      children: [
        if (rings)
          ..._week(stores.insights.rings(), unit)
        else ...[
          WavesCard(
            exercises: report.exercises,
            trained: report.trained,
            frame: timeframe.value,
            today: stores.now(),
            unit: unit,
            shape: stores.profile.profile?.figure ?? FigureShape.female,
            controller: _controller,
          ),
          if (picked != null)
            BelowCard(
              child: ZButton(
                'Open exercise',
                onPressed: () =>
                    unawaited(Routes.exerciseInfo(context, picked)),
              ),
            ),
          if (listed.isNotEmpty)
            BelowCard(
              child: StrengthList(
                exercises: listed,
                unit: unit,
                frame: timeframe.value,
                today: stores.now(),
                picked: picked,
                onTap: _pick,
              ),
            ),
        ],
      ],
    );
  }

  /// 7 days: the growth rings and the exercises of the week.
  List<Widget> _week(StrengthRings rings, WeightUnit unit) {
    final muscle = _controller.muscle;
    final listed = [
      for (final e in rings.exercises)
        if (muscle == null || e.exercise.main == muscle) e,
    ];
    return [
      RingsCard(
        rings: rings,
        muscle: muscle,
        onMuscle: _controller.toggleMuscle,
      ),
      if (listed.isNotEmpty)
        BelowCard(
          child: RingsList(
            exercises: listed,
            unit: unit,
            onTap: (id) => unawaited(Routes.exerciseInfo(context, id)),
          ),
        ),
    ];
  }
}
