import 'dart:async';
import 'dart:ui' show PictureRecorder;

import 'package:material_ui/material_ui.dart';

import '../../domain/exercise.dart';
import '../../domain/plate_machine.dart';
import '../../domain/profile.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import 'machines/lock_motion.dart';
import 'machines/machine_scene.dart';
import 'plate_stack.dart';
import 'solid_plates.dart';

/// Builds the machine of [exercise] while nothing moves, so that its picker
/// comes in without a hitch. It shows only [child].
class MachineAhead extends StatefulWidget {
  const MachineAhead({required this.exercise, required this.child, super.key});

  /// The exercise that may be picked for next.
  final ExerciseInfo? exercise;
  final Widget child;

  /// A card that has just come in is still for this long before.
  static const wait = Duration(milliseconds: 400);

  /// Whether [machine] was built and drawn in the colours of [tones].
  @visibleForTesting
  static bool isReady(PlateMachine machine, PickerTones tones) =>
      _MachineAheadState._ready.contains((machine, tones));

  @override
  State<MachineAhead> createState() => _MachineAheadState();
}

class _MachineAheadState extends State<MachineAhead> {
  static final _ready = <(PlateMachine, PickerTones)>{};
  Timer? _next;
  (PlateMachine, PickerTones)? _waiting;

  /// What the picker of the exercise draws, null for one without a machine.
  PlateMachine? get _machine {
    final exercise = widget.exercise;
    if (exercise == null) return null;
    final machine = plateMachineOf(exercise.id);
    return switch (exercise.equipment) {
      Equipment.machine when exercise.loadsPlates => machine,
      Equipment.barbell when machine == PlateMachine.floorBar => machine,
      _ => null,
    };
  }

  void _look() {
    final machine = _machine;
    final wanted = machine == null ? null : (machine, context.art.pickers);
    if (wanted == _waiting) return;
    _next?.cancel();
    _waiting = wanted;
    if (wanted == null || _ready.contains(wanted)) return;
    _next = Timer(MachineAhead.wait, () => _build(wanted));
  }

  /// First the model and then its picture, with a frame in between.
  void _build((PlateMachine, PickerTones) wanted) {
    modelOf(wanted.$1, wanted.$2);
    _next = Timer(ZMotion.press, () {
      _draw(wanted);
      _ready.add(wanted);
    });
  }

  /// The model keeps what it works out for the pose the picker opens with.
  static void _draw((PlateMachine, PickerTones) wanted) {
    final (machine, tones) = wanted;
    final model = modelOf(machine, tones);
    final numbers = SolidNumbers();
    final recorder = PictureRecorder();
    MachineScene(
      model,
      SolidPlates(
        stack: PlateStack(
          wide: (weight) => SolidPlates.wide(weight, WeightUnit.kg),
          room: model.peg.room,
        )..show(const [20], still: true),
        unit: WeightUnit.kg,
        colours: PlateColours.zenith,
        numbers: numbers,
        tones: tones,
      ),
      LockMotion()..open(),
    ).draw(Canvas(recorder), 0);
    recorder.endRecording().dispose();
    numbers.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _look();
  }

  @override
  void didUpdateWidget(MachineAhead old) {
    super.didUpdateWidget(old);
    _look();
  }

  @override
  void dispose() {
    _next?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
