import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/app_state.dart';
import '../../app/routes.dart';
import '../../domain/insights.dart';
import '../../domain/muscle.dart';
import '../../domain/profile.dart';
import '../../domain/stores.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/navigation.dart';
import '../../ui/surfaces.dart';
import 'lift_row.dart';
import 'strength_controller.dart';
import 'strength_curve.dart';
import 'strength_figures.dart';
import 'strength_texts.dart';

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
      builder: (context, _) => _page(context, stores, timeframe),
    );
  }

  Widget _page(
    BuildContext context,
    AppStores stores,
    ValueNotifier<Timeframe> timeframe,
  ) {
    final report = stores.insights.strength(
      timeframe.value,
      muscle: _controller.muscle,
    );
    return ZPage(
      header: ZHeader(
        title: 'Strength',
        trailing: ZTimeframeButton(
          value: timeframe.value,
          onChanged: (frame) => timeframe.value = frame,
        ),
      ),
      children: [
        StrengthFigures(
          shape: stores.profile.profile?.figure ?? FigureShape.female,
          withData: report.musclesWithData,
          selected: _controller.muscle,
          onFigure: _controller.toggleMuscle,
          onChip: _controller.showMuscle,
        ),
        _exercises(context, stores, report, timeframe.value),
      ],
    );
  }

  Widget _exercises(
    BuildContext context,
    AppStores stores,
    StrengthReport report,
    Timeframe frame,
  ) {
    const side = ZSize.cardPadding;
    final unit = stores.profile.profile?.unit ?? WeightUnit.kg;
    final chosen = _controller.chosenOf(report);
    return ZCard(
      padding: const EdgeInsets.fromLTRB(side, 16, side - LiftRow.overhang, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (report.exercises.isEmpty)
            _none(context)
          else
            Padding(
              padding: const EdgeInsets.only(right: LiftRow.overhang),
              child: StrengthCurve(
                report: report,
                frame: frame,
                today: stores.now(),
                controller: _controller,
              ),
            ),
          for (final strength in report.exercises)
            _row(context, strength, unit, identical(strength, chosen)),
        ],
      ),
    );
  }

  Widget _row(
    BuildContext context,
    ExerciseStrength strength,
    WeightUnit unit,
    bool chosen,
  ) {
    final split = _controller.split;
    // Split, a first tap picks the line and a second one opens it.
    final opens = !split || chosen;
    return LiftRow(
      name: strength.exercise.name,
      detail: spanText(strength.fromKg, strength.toKg, unit),
      value: percentText(strength.gainPercent),
      chosen: split ? chosen : null,
      arrow: opens,
      onTap: () => opens
          ? unawaited(Routes.exerciseProgress(context, strength.exercise.id))
          : _controller.choose(strength.exercise.id),
    );
  }

  Widget _none(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(0, 2, LiftRow.overhang, 12),
    child: Text(switch (_controller.muscle) {
      final muscle? => 'No ${muscle.label.toLowerCase()} exercises yet',
      null => repeatFirstText,
    }, style: ZText.body.copyWith(color: context.z.inkSoft)),
  );
}
