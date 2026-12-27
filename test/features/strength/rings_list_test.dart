import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/features/strength/rings_list.dart';
import 'package:zenith/ui/lift_row.dart';

import '../../helpers/redesign_checks.dart';
import '../../helpers/rings.dart';

void main() {
  testWidgets('writes the change, Same and a first time', (tester) async {
    final opened = <String>[];
    await pumpZ(
      tester,
      RingsList(
        exercises: [
          ringExercise('Deadlift', Muscle.back, 134, 126),
          ringExercise('Row', Muscle.back, 37.2, 37),
          ringExercise('Fly', Muscle.chest, 24),
        ],
        unit: WeightUnit.kg,
        onTap: opened.add,
      ),
    );

    final rows = tester.widgetList<LiftRow>(find.byType(LiftRow)).toList();
    expect(
      [for (final r in rows) (r.detail, r.value)],
      [('126 to 134 kg', '+6%'), ('37 kg', 'Same'), ('', '24 kg')],
    );
    await tester.tap(find.text('Fly'));
    expect(opened, ['Fly']);
  });
}
