import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/app_state.dart';
import '../../domain/calendar.dart';
import '../../domain/insights.dart';
import '../../domain/muscle.dart';
import '../../domain/profile.dart';
import '../../domain/stores.dart';
import '../../ui/navigation.dart';
import '../../ui/surfaces.dart';
import 'muscle_card.dart';
import 'volume_controller.dart';
import 'volume_exercises.dart';
import 'volume_hero.dart';

/// Sets or weight per week, per muscle and per exercise.
class VolumePage extends StatefulWidget {
  const VolumePage({this.muscle, super.key});

  /// The filter to open with.
  final Muscle? muscle;

  @override
  State<VolumePage> createState() => _VolumePageState();
}

class _VolumePageState extends State<VolumePage> {
  late final _controller = VolumeController(muscle: widget.muscle);
  ValueNotifier<Timeframe>? _timeframe;

  /// A week picked in one timeframe says nothing in another.
  void _forgetWeek() => _controller.chooseBlock(null);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final timeframe = AppState.of(context).timeframe;
    if (timeframe == _timeframe) return;
    _timeframe?.removeListener(_forgetWeek);
    _timeframe = timeframe..addListener(_forgetWeek);
  }

  @override
  void dispose() {
    _timeframe?.removeListener(_forgetWeek);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stores = AppScope.of(context);
    final timeframe = _timeframe!;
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

  Widget _page(AppStores stores, ValueNotifier<Timeframe> timeframe) {
    final frame = timeframe.value;
    final weightUnit = stores.profile.profile?.unit ?? WeightUnit.kg;
    VolumeReport read(VolumeUnit unit) => stores.insights.volume(
      frame,
      unit: unit,
      muscle: _controller.muscle,
      part: _controller.part,
      block: _controller.block,
    );
    // The muscles and exercises are counted in reps, the chart in either.
    final reps = read(VolumeUnit.reps);
    // Six months and longer begin with the first week that was trained.
    final long = daysBack(frame) >= daysBack(Timeframe.months6);
    final first = long ? reps.firstBar : 0;
    return ZPage(
      header: ZHeader(
        title: 'Volume',
        trailing: ZTimeframeButton(
          value: frame,
          onChanged: (chosen) => timeframe.value = chosen,
        ),
      ),
      children: [
        VolumeHero(
          report: _controller.unit == VolumeUnit.reps
              ? reps
              : read(VolumeUnit.kg),
          frame: frame,
          weightUnit: weightUnit,
          today: stores.now(),
          controller: _controller,
          first: first,
        ),
        MuscleCard(
          reps: reps,
          shape: stores.profile.profile?.figure ?? FigureShape.female,
          controller: _controller,
          frame: frame,
          first: first,
          weightUnit: weightUnit,
        ),
        VolumeExercises(
          report: reps,
          frame: frame,
          oneWeek: _controller.block != null,
          weightUnit: weightUnit,
          onShowAll: _controller.showAll,
        ),
      ],
    );
  }
}
