import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/features/history/workout_menu_sheet.dart';

import '../../helpers/redesign_checks.dart';
import 'history_harness.dart';

void main() {
  testWidgets('closes before it deletes', (tester) async {
    var deleted = 0;
    await pumpOpener(
      tester,
      (context) =>
          showWorkoutMenu(context, name: 'Push day', onDelete: () => deleted++),
    );
    expect(find.text('Push day'), findsOneWidget);
    await expectAccessibleTargets(tester);

    await tap(tester, 'Delete workout');

    expect(deleted, 1);
    expect(find.text('Push day'), findsNothing);
  });
}
