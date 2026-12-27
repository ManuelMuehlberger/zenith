import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/features/workouts/carry.dart';
import 'package:zenith/features/workouts/carry_steps.dart';
import 'package:zenith/features/workouts/shelves.dart';
import 'package:zenith/features/workouts/workouts_selection.dart';

void main() {
  testWidgets('a step goes one place, within the folder', (tester) async {
    WorkoutPlan plan(String id, [String? folderId]) => WorkoutPlan(
      id: id,
      name: id,
      style: CoverStyle.mosaic,
      color: CoverColor.orange,
      folderId: folderId,
    );
    final moves = <Move>[];
    final carry = Carry(
      vsync: tester,
      selection: WorkoutsSelection(),
      onMove: moves.add,
      onNewFolder: (_) {},
    );
    addTearDown(carry.dispose);
    carry.shelves = shelvesOf(
      [plan('a'), plan('b'), plan('c'), plan('x', 'f'), plan('y', 'f')],
      const [PlanFolder(id: 'f', name: 'F'), PlanFolder(id: 'g', name: 'G')],
    );
    void act(Map<CustomSemanticsAction, VoidCallback> steps, String label) {
      steps[CustomSemanticsAction(label: label)]!();
      carry.stored();
    }

    act(planSteps(carry, 'a'), 'Move down');
    act(planSteps(carry, 'b'), 'Move down');
    act(planSteps(carry, 'y'), 'Move up');
    act(folderSteps(carry, 'g'), 'Move up');
    expect(
      [
        for (final move in moves)
          (move.id, move.before, move is PlanMove ? move.folderId : '-'),
      ],
      [('a', 'c', null), ('b', null, null), ('y', 'x', 'f'), ('g', 'f', '-')],
    );
    expect(planSteps(carry, 'x').keys.map((a) => a.label), ['Move down']);
    expect(folderSteps(carry, 'f').keys.map((a) => a.label), ['Move down']);

    // Not while another move is stored.
    carry.step(const PlanMove('a', null));
    carry.step(const PlanMove('b', null));
    expect(moves.last.id, 'a');
  });
}
