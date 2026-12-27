import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../domain/dumbbells.dart';
import '../../domain/exercise.dart';
import '../../domain/plan.dart';
import '../../domain/plate_machine.dart';
import '../../domain/profile.dart';
import '../../domain/stores.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/haptics.dart';
import '../../ui/surfaces.dart';
import '../../ui/training.dart';
import 'plan_controller.dart';

/// The reps a plan can have.
const _mostReps = 50;

/// One set of a plan, for its pickers.
typedef PickedSet = ({
  PlanController controller,
  String plannedId,
  int index,
  WeightUnit unit,
});

SetEntry? _setOf(PickedSet pick) =>
    pick.controller.exercise(pick.plannedId)?.sets.elementAtOrNull(pick.index);

void _change(PickedSet pick, SetEntry next) {
  final sets = pick.controller.exercise(pick.plannedId)?.sets;
  if (sets == null) return;
  pick.controller.setSets(pick.plannedId, [
    for (final (i, set) in sets.indexed) i == pick.index ? next : set,
  ]);
}

/// The set's name, and large what is picked.
Future<void> _sheet(
  BuildContext page,
  PickedSet pick, {
  required String Function() value,
  required String unit,
  required Listenable changes,
  required WidgetBuilder builder,
}) {
  final sets = pick.controller.exercise(pick.plannedId)!.sets;
  return showZSheet<void>(
    page,
    title: setName([for (final set in sets) set.kind], pick.index),
    titleEnd: (_) => ListenableBuilder(
      listenable: changes,
      builder: (context, _) => _Large(value(), unit),
    ),
    scrolls: false,
    builder: builder,
  );
}

/// The grid of reps over the page. A tap picks and closes.
Future<void> showRepsPicker(BuildContext page, PickedSet pick) {
  if (_setOf(pick) == null) return Future.value();
  return _sheet(
    page,
    pick,
    value: () => '${_setOf(pick)?.reps ?? ''}',
    unit: 'reps',
    changes: pick.controller,
    builder: (sheet) => ZNumberGrid(
      count: _mostReps,
      chosen: _setOf(pick)!.reps,
      noun: 'rep',
      onPick: (reps) {
        unawaited(Haptics.lightImpact());
        _change(pick, _setOf(pick)!.copyWith(reps: reps));
        Navigator.of(sheet).pop();
      },
    ),
  );
}

/// The weight picker of the equipment over the page. [start] stands for a set
/// without a weight of its own.
Future<void> showWeightPicker(
  BuildContext page,
  PickedSet pick, {
  required double start,
}) async {
  if (_setOf(pick) == null) return;
  final stores = AppScope.of(page);
  // What was tapped onto the bar, while the picker is open.
  List<double>? plates;
  var again = true;
  while (again) {
    if (!page.mounted) return;
    again = false;
    final changes = Listenable.merge([
      pick.controller,
      pick.controller.exercises,
      stores.profile,
    ]);
    double kg() {
      final set = _setOf(pick);
      return set == null || set.kg == 0 ? start : set.kg;
    }

    var entered = false;
    double shown() => entered ? _setOf(pick)!.kg : kg();
    await _sheet(
      page,
      pick,
      value: () => loadText(
        shownWeight(shown(), pick.unit),
        pick.controller.exercise(pick.plannedId)?.exercise.equipment,
      ),
      unit: pick.unit.name,
      changes: changes,
      builder: (sheet) => ListenableBuilder(
        listenable: changes,
        builder: (context, _) => _Weight(
          pick: pick,
          profile: stores.profile,
          kg: shown(),
          plates: plates,
          onKg: (kg) {
            final set = _setOf(pick);
            if (set == null) return;
            entered = true;
            _change(pick, set.copyWith(kg: kg));
          },
          onPlates: (next) => plates = next,
          onSizes: () {
            again = true;
            Navigator.of(sheet).pop();
          },
          onDone: () => Navigator.of(sheet).pop(),
        ),
      ),
    );
    // The sizes of the gym are a sheet of their own, in place of the picker.
    if (again && page.mounted) await _sizes(page, pick.unit, stores.profile);
  }
}

Future<void> _sizes(BuildContext page, WeightUnit unit, ProfileStore store) =>
    showDumbbellSizesSheet(
      page,
      dumbbells: store.profile?.dumbbells ?? Dumbbells.usual(unit),
      unit: unit,
      onChanged: (next) {
        final profile = store.profile;
        if (profile != null) {
          unawaited(store.save(profile.withDumbbells(next)));
        }
      },
    );

class _Weight extends StatelessWidget {
  const _Weight({
    required this.pick,
    required this.profile,
    required this.kg,
    required this.plates,
    required this.onKg,
    required this.onPlates,
    required this.onSizes,
    required this.onDone,
  });
  final PickedSet pick;
  final ProfileStore profile;
  final double kg;
  final List<double>? plates;
  final ValueChanged<double> onKg;
  final ValueChanged<List<double>?> onPlates;
  final VoidCallback onSizes;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final planned = pick.controller.exercise(pick.plannedId);
    if (planned == null) return const SizedBox.shrink();
    final dumbbells = profile.profile?.dumbbells ?? Dumbbells.usual(pick.unit);
    return ZWeightFrame(
      equipment: planned.exercise.equipment,
      kg: kg,
      unit: pick.unit,
      dumbbells: dumbbells,
      onChanged: onKg,
      onStep: () => onPlates(null),
      onDone: onDone,
      picker: (room) => _picker(planned.exercise.id, dumbbells, room),
    );
  }

  Widget _picker(String exerciseId, Dumbbells dumbbells, double room) {
    final exercises = pick.controller.exercises;
    // The plan holds the exercise as it was when it was added.
    final info =
        exercises.byId(exerciseId) ??
        pick.controller.exercise(pick.plannedId)!.exercise;
    final unit = pick.unit;
    final own = profile.profile;
    return ZWeightPicker(
      equipment: info.equipment,
      kg: kg,
      unit: unit,
      onChanged: (shown) => onKg(kgOfShown(shown, info.equipment, unit)),
      loadsPlates: info.loadsPlates,
      machine: plateMachineOf(info.id),
      onLoadsPlates: info.equipment == Equipment.machine
          ? (value) => unawaited(exercises.setLoadsPlates(info.id, value))
          : null,
      colours: own?.plateColours ?? PlateColours.zenith,
      platesOff:
          (unit == WeightUnit.kg ? own?.platesOffKg : own?.platesOffLb) ??
          const [],
      plates: plates,
      onPlates: onPlates,
      dumbbells: dumbbells,
      onDumbbells: onSizes,
      room: room,
    );
  }
}

/// The number at the right of the title.
class _Large extends StatelessWidget {
  const _Large(this.value, this.unit);
  final String value;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);
    return Semantics(
      container: true,
      label: '$value $unit',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        spacing: 5,
        children: [
          Text(
            value,
            textScaler: scaler,
            style: ZText.number.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          Text(
            unit,
            textScaler: scaler,
            style: ZText.name.copyWith(color: context.z.inkSoft),
          ),
        ],
      ),
    );
  }
}
