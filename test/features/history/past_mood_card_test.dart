import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/features/history/past_mood_card.dart';
import 'package:zenith/ui/icons.dart';

import '../../helpers/redesign_checks.dart';
import 'history_harness.dart';

void main() {
  for (final (mood, note, label) in [
    (4, 'Slept well.', 'Good, Slept well.'),
    (1, '', 'Bad'),
    (null, 'Slept well.', 'Note, Slept well.'),
    (null, '', 'How was it?'),
  ]) {
    testWidgets('says "$label" and opens', (tester) async {
      var taps = 0;
      await pumpCard(
        tester,
        PastMoodCard(mood: mood, note: note, onTap: () => taps++),
      );

      await tap(tester, label);

      expect(taps, 1);
      if (mood != null) expect(label, startsWith(moodWord(mood)));
      expect(
        find.byType(MoodFace),
        mood == null ? findsNothing : findsOneWidget,
      );
      await expectAccessibleTargets(tester);
    });
  }

  testWidgets('fits large text', (tester) async {
    await pumpCard(
      tester,
      PastMoodCard(mood: 4, note: 'word ' * 40, onTap: () {}),
      textScale: 2,
      width: 360,
    );

    expect(tester.takeException(), isNull);
  });
}
