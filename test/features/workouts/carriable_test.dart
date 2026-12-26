import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/workouts/carriable.dart';
import 'package:zenith/features/workouts/folder_stack.dart';

import 'workouts_harness.dart';

double _scale(WidgetTester tester) => tester
    .widget<AnimatedScale>(
      find
          .descendant(
            of: find.byType(CarriedCard),
            matching: find.byType(AnimatedScale),
          )
          .first,
    )
    .scale;

void main() {
  testWidgets('over what is closed the card is small and above the finger', (
    tester,
  ) async {
    await pumpWorkouts(tester, size: const Size(390, 1100));
    final finger = await lift(tester, 'Leg day, Yesterday');
    expect(_scale(tester), 0.95);
    final folder = tester.getRect(find.byType(FolderStack).first);
    await carryTo(tester, finger, folder.bottomCenter - const Offset(0, 36));
    expect(_scale(tester), 0.6);
    final carried = find.descendant(
      of: find.byType(CarriedCard),
      matching: find.text('Leg day'),
    );
    // The name of the folder can be read.
    expect(tester.getBottomLeft(carried).dy, lessThan(folder.bottom - 48));
    await letGo(tester, finger);
    await endNotes(tester);
  });

  testWidgets('a short press opens, a long one does not', (tester) async {
    await pumpWorkouts(tester);
    final short = await tester.startGesture(
      tester.getCenter(control('Leg day, Yesterday')),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await short.up();
    await tester.pumpAndSettle();
    expect(find.text('Front squat'), findsOneWidget);

    final long = await lift(tester, 'Leg day, Yesterday');
    // An open card is carried closed.
    expect(find.text('Front squat'), findsNothing);
    await letGo(tester, long);
    expect(find.text('Front squat'), findsOneWidget);
  });

  testWidgets('screen readers find the carried card once', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpWorkouts(tester);
    final finger = await lift(tester, 'Leg day, Yesterday');
    expect(find.semantics.byLabel('Leg day, Yesterday'), findsNothing);
    await letGo(tester, finger);
    expect(find.semantics.byLabel('Leg day, Yesterday'), findsOne);
    semantics.dispose();
  });
}
