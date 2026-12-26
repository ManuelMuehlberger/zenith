import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/insights/mood_card.dart';
import 'package:zenith/ui/card_flight.dart';

import '../../helpers/dark.dart';
import '../../helpers/mood_history.dart';
import '../../helpers/redesign_checks.dart';
import 'insights_harness.dart';

Widget _card(List<(int, int)> rated, [VoidCallback? onTap]) {
  final moods = moodList(rated);
  return MoodCard(
    moods: moods,
    first: moods.first.at,
    today: moodToday,
    onTap: onTap ?? () {},
  );
}

void main() {
  testWidgets('says what changed and opens on a tap', (tester) async {
    var taps = 0;
    await pumpCard(tester, _card(longMoods(), () => taps++));

    expect(find.text('Mood'), findsOneWidget);
    expect(find.text('Brighter lately'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel(RegExp('^Mood, Brighter lately, ')));
    expect(taps, 1);
    await expectAccessibleTargets(tester);
  });

  testWidgets('says that it is the first mood', (tester) async {
    await pumpCard(tester, _card([(0, 4)]));

    expect(find.text('Your first mood'), findsOneWidget);
    expect(find.text('rate each workout to see patterns'), findsOneWidget);
  });

  testWidgets('fits large text on a narrow phone', (tester) async {
    await pumpCard(tester, _card(longMoods()), textScale: 2, width: 320);

    expect(tester.takeException(), isNull);
  });

  testWidgets('hands its words to the page it opens', (tester) async {
    await pumpCard(tester, _card(longMoods()));
    final face = tester.widget<CardFace>(find.byType(CardFace));
    final inCard = tester.getTopLeft(find.text('Brighter lately'));
    final card = tester.getTopLeft(find.byType(MoodCard));
    expect(face.tag, 'mood');

    await pumpCard(tester, face.words);

    expect(
      tester.getTopLeft(find.text('Brighter lately')) -
          tester.getTopLeft(find.byWidget(face.words)),
      inCard - card,
    );
  });

  testWidgets('keeps dark words and arrow on orange in dark', (tester) async {
    await pumpCard(tester, inDark(_card(longMoods())));

    expectTextsRead(tester, find.byType(MoodCard));
    expectIconsRead(tester, find.byType(MoodCard));
  });
}
