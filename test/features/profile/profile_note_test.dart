import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/profile/profile_note.dart';

import '../../helpers/redesign_checks.dart';
import 'profile_harness.dart';

void main() {
  testWidgets('arrives after the page that asked was left', (tester) async {
    late NavigatorState navigator;
    await pumpZ(
      tester,
      Builder(
        builder: (context) {
          navigator = Navigator.of(context);
          return const SizedBox.shrink();
        },
      ),
    );

    noteOn(navigator, 'Backup restored');
    await tester.pumpAndSettle();

    expect(find.text('Backup restored'), findsOneWidget);
    await passNote(tester);
    expect(find.text('Backup restored'), findsNothing);
  });

  testWidgets('can be taken back', (tester) async {
    late NavigatorState navigator;
    var undos = 0;
    await pumpZ(
      tester,
      Builder(
        builder: (context) {
          navigator = Navigator.of(context);
          return const SizedBox.shrink();
        },
      ),
    );
    noteOn(navigator, '3 workouts are back', onUndo: () => undos++);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();

    expect(undos, 1);
    expect(find.text('3 workouts are back'), findsNothing);
  });

  testWidgets('does nothing once the app is gone', (tester) async {
    late NavigatorState navigator;
    await pumpZ(
      tester,
      Builder(
        builder: (context) {
          navigator = Navigator.of(context);
          return const SizedBox.shrink();
        },
      ),
    );
    await tester.pumpWidget(const SizedBox.shrink());

    noteOn(navigator, 'Backup restored');
    await tester.pump();

    expect(tester.takeException(), isNull);
  });
}
