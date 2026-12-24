import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/features/own_exercise/picture_row.dart';

import '../../helpers/redesign_checks.dart';
import 'own_exercise_harness.dart';

void main() {
  testWidgets('adds without a picture, removes with one', (tester) async {
    final calls = <String>[];
    PictureRow row(String? path) => PictureRow(
      path: path,
      onAdd: () => calls.add('add'),
      onRemove: () => calls.add('remove'),
    );

    await pumpZ(tester, row(null));
    await tap(tester, 'Add a picture');
    await pumpZ(tester, row('/nowhere.jpg'));
    await tap(tester, 'Remove');

    expect(calls, ['add', 'remove']);
    await expectAccessibleTargets(tester);
    await expectFitsLargeText(tester, row('/nowhere.jpg'));
  });
}
