import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/app_state.dart';
import '../../app/routes.dart';
import '../../domain/insights.dart';
import '../../domain/muscle.dart';
import '../../domain/profile.dart';
import '../../domain/stores.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/navigation.dart';
import '../../ui/surfaces.dart';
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
  final _card = GlobalKey();

  @override
  void dispose() {
    _controller.dispose();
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

  /// A row picks its wave and brings the card into view.
  void _pick(String id) {
    _controller.toggleExercise(id);
    final card = _card.currentContext;
    if (card == null) return;
    unawaited(
      Scrollable.ensureVisible(
        card,
        duration: ZMotion.calm(context) ? Duration.zero : ZMotion.card,
        curve: ZMotion.settle,
      ),
    );
  }

  Widget _page(AppStores stores, ValueNotifier<Timeframe> timeframe) {
    final report = stores.insights.strength(timeframe.value);
    final unit = stores.profile.profile?.unit ?? WeightUnit.kg;
    final muscle = _controller.muscle;
    final listed = [
      for (final e in report.exercises)
        if (muscle == null || e.exercise.main == muscle) e,
    ];
    final picked = _controller.picked;
    return ZPage(
      header: ZHeader(
        title: 'Strength',
        trailing: ZTimeframeButton(
          value: timeframe.value,
          onChanged: (frame) => timeframe.value = frame,
        ),
      ),
      children: [
        WavesCard(
          key: _card,
          exercises: report.exercises,
          frame: timeframe.value,
          today: stores.now(),
          unit: unit,
          shape: stores.profile.profile?.figure ?? FigureShape.female,
          controller: _controller,
        ),
        if (picked != null)
          ZButton(
            'Open exercise',
            onPressed: () =>
                unawaited(Routes.exerciseProgress(context, picked)),
          ),
        if (listed.isNotEmpty)
          StrengthList(
            exercises: listed,
            unit: unit,
            picked: picked,
            onTap: _pick,
          ),
      ],
    );
  }
}
