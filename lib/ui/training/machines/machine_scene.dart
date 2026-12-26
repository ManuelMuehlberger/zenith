import 'package:material_ui/material_ui.dart';

import '../../../domain/plate_machine.dart';
import '../../../theme/palettes.dart';
import '../../solid/solid_canvas.dart';
import '../../solid/solid_model.dart';
import '../../solid/space.dart';
import '../plate_drawings.dart';
import '../solid_plates.dart';
import 'arm_machines.dart';
import 'bar_machines.dart';
import 'lock_motion.dart';
import 'machine_kit.dart';
import 'sled_machines.dart';

final _models = <(PlateMachine, PickerTones), MachineModel>{};

/// The model of [machine] in the colours of [tones]. It is built once for each.
// policy: allow-public-api shared by the picker and its drawing
MachineModel modelOf(
  PlateMachine machine, [
  PickerTones tones = PickerTones.light,
]) => _models[(machine, tones)] ??= switch (machine) {
  PlateMachine.arm => LoadedArm.model(tones),
  PlateMachine.legPress => LegPress.model(tones),
  PlateMachine.hackSquat => HackSquat.model(tones),
  PlateMachine.calfRaise => CalfRaise.model(tones),
  PlateMachine.smith => SmithMachine.model(tones),
  PlateMachine.floorBar => FloorBar.model(tones),
};

/// A machine with its plates.
// policy: allow-public-api drawing of the plate machine picker
class MachineScene extends PickerDrawing {
  MachineScene(
    this.model,
    this.plates,
    this.motion, {
    this.bothSides = true,
    super.repaint,
  }) : super(model.high);
  final MachineModel model;
  final SolidPlates plates;
  final LockMotion motion;

  /// Whether the other side is loaded too.
  final bool bothSides;

  static final _cameras = <MachineModel, Camera>{};

  /// Kept, as the solids are worked out for one camera.
  Camera get _camera => _cameras[model] ??= Camera(
    eye: model.eye,
    target: model.target,
    focus: 659.8,
    middle: Offset(195, model.high / 2),
  );

  static Pose _loaded(Peg peg, Pose pose) =>
      pose.moved(0, 0, peg.start) * Pose.size(peg.scale);

  Pose get _peg => _loaded(model.peg, model.peg.pose(motion));

  @override
  void draw(Canvas canvas, double end) {
    final solid = SolidCanvas(canvas, _camera);
    final groups = [
      for (final group in model.groups) (group.solids, group.pose(motion)),
    ];
    final front = model.inFront;
    final before = [if (front != null) (front.solids, front.pose(motion))];
    if (model.floor case final floor?) {
      _shadow(solid, [...groups, ...before], floor);
    }
    if (model.farPeg case final far?) _farSide(solid, far);
    drawGroups(canvas, _camera, groups);
    plates.paint(solid, _peg);
    _restOfPeg(solid, model.peg);
    drawGroups(canvas, _camera, before);
  }

  void _shadow(
    SolidCanvas solid,
    List<(SolidGroup, Pose)> groups,
    double floor,
  ) {
    final path = plates.fallen(solid, _peg, floor);
    if (model.farPeg case final far? when bothSides) {
      path.addPath(
        plates.fallen(solid, _loaded(far, far.pose(motion)), floor),
        Offset.zero,
      );
    }
    for (final (group, pose) in groups) {
      path.addPath(group.shade(_camera, pose, floor), Offset.zero);
    }
    solid.canvas.drawPath(
      path,
      Paint()
        ..color = plates.tones.solidShade
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
  }

  void _farSide(SolidCanvas solid, Peg peg) {
    final pose = peg.pose(motion);
    solid.solid(
      Parts.rod,
      pose * Pose.size(.262 * peg.scale, peg.long),
      Parts.steel,
    );
    if (bothSides) plates.paintBehind(solid, _loaded(peg, pose));
  }

  /// What stands out of the plates.
  void _restOfPeg(SolidCanvas solid, Peg peg) {
    final pose = peg.pose(motion);
    final free = peg.clip
        ? Parts.paintClip(solid, _peg, plates.stack, tones: plates.tones)
        : plates.stack.end;
    final from = peg.start + free * peg.scale;
    solid
      ..solid(
        Parts.rod,
        pose.moved(0, 0, from) * Pose.size(.262 * peg.scale, peg.long - from),
        Parts.steel,
      )
      ..solid(
        Parts.rod,
        pose.moved(0, 0, peg.long - .02) * Pose.size(.29 * peg.scale, .08),
        Parts.rubber(plates.tones),
      );
  }

  /// The place in the load of the plate that was touched.
  int? plateAt(Offset at) => plates.hit(_camera, _peg, at);

  @override
  bool shouldRepaint(MachineScene old) => true;
}
