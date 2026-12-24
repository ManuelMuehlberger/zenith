import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/features/history/workout_row.dart';
import 'package:zenith/ui/icons.dart';

import '../../helpers/redesign_checks.dart';
import 'history_harness.dart';

void main() {
  testWidgets('says name, day, time and mood and opens', (tester) async {
    var taps = 0;
    await pumpCard(
      tester,
      WorkoutRow(
        december(sampleStores(), 16),
        subtitle: 'Wed 16 Dec',
        onTap: () => taps++,
      ),
    );

    await tap(tester, 'Push day, Wed 16 Dec, 52 min, ${moodWord(4)}');

    expect(taps, 1);
    expect(find.byType(MoodFace), findsOneWidget);
    await expectAccessibleTargets(tester);
  });

  testWidgets('has no face without a mood', (tester) async {
    await pumpCard(
      tester,
      WorkoutRow(december(sampleStores(), 11), subtitle: 'x', onTap: () {}),
    );

    expect(find.byType(MoodFace), findsNothing);
  });

  testWidgets('moves the time below the name with large text', (tester) async {
    await pumpCard(
      tester,
      WorkoutRow(december(sampleStores(), 16), subtitle: 'x', onTap: () {}),
      textScale: 2,
      width: 360,
    );

    expect(
      tester.getTopLeft(find.text('52 min')).dy,
      greaterThan(tester.getTopLeft(find.text('Push day')).dy),
    );
    expect(tester.takeException(), isNull);
  });
}
