import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/plate_machine.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/training/machine_ahead.dart';

import '../../helpers/redesign_checks.dart';

ExerciseInfo _exercise(
  String id, {
  Equipment equipment = Equipment.machine,
  bool plates = true,
}) => ExerciseInfo(
  id: id,
  name: id,
  kind: ExerciseKind.strength,
  equipment: equipment,
  loadsPlates: plates,
);

Future<void> _show(WidgetTester tester, ExerciseInfo? exercise) =>
    pumpZ(tester, MachineAhead(exercise: exercise, child: const Text('Page')));

Future<void> _wait(WidgetTester tester) async {
  await tester.pump(MachineAhead.wait);
  await tester.pump(ZMotion.press);
}

bool _isReady(PlateMachine machine) =>
    MachineAhead.isReady(machine, PickerTones.light);

void main() {
  testWidgets('the machine is ready shortly after its exercise came', (
    tester,
  ) async {
    await _show(tester, _exercise('leg-press'));
    expect(find.text('Page'), findsOneWidget);
    expect(_isReady(PlateMachine.legPress), isFalse);

    await _wait(tester);
    expect(_isReady(PlateMachine.legPress), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an exercise that was only passed is left out', (tester) async {
    await _show(tester, _exercise('hack-squat-machine'));
    await tester.pump(MachineAhead.wait ~/ 2);
    await _show(
      tester,
      _exercise('t-bar-row', equipment: Equipment.barbell, plates: false),
    );
    await _wait(tester);

    expect(_isReady(PlateMachine.hackSquat), isFalse);
    expect(_isReady(PlateMachine.floorBar), isTrue);
  });

  testWidgets('without plates there is no machine to build', (tester) async {
    for (final exercise in [
      null,
      _exercise('seated-calf-raise', plates: false),
      _exercise('smith-machine-squat', equipment: Equipment.barbell),
    ]) {
      await _show(tester, exercise);
      await _wait(tester);
    }

    expect(_isReady(PlateMachine.calfRaise), isFalse);
    expect(_isReady(PlateMachine.smith), isFalse);
  });
}
