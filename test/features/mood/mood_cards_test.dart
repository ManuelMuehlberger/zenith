import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/mood.dart';
import 'package:zenith/domain/mood_changes.dart';
import 'package:zenith/domain/mood_groups.dart';
import 'package:zenith/features/mood/mood_cards.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/icons.dart';
import 'package:zenith/ui/mood_mouths.dart';

import '../../helpers/contrast.dart';
import '../../helpers/dark.dart';
import '../../helpers/mood_history.dart';
import '../../helpers/redesign_checks.dart';

Future<void> _pump(WidgetTester tester, Widget card, {double textScale = 1}) =>
    pumpZ(tester, SingleChildScrollView(child: card), textScale: textScale);

void main() {
  testWidgets('a change is a row that can be tapped', (tester) async {
    MoodChange? tapped;
    final change = MoodChange(
      MoodChangeKind.darkest,
      DateTime(2026, 7),
      DateTime(2026, 8, 31),
    );
    await _pump(
      tester,
      MoodChangesCard(
        changes: [change],
        unit: MoodUnit.month,
        today: moodToday,
        onTap: (c) => tapped = c,
      ),
    );

    await tester.tap(
      find.bySemanticsLabel('Darkest stretch, July to August 2026'),
    );

    expect(tapped, same(change));
    await expectAccessibleTargets(tester);
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('lists workouts with their mood, text $scale', (tester) async {
      final tapped = <String>[];
      await _pump(
        tester,
        MoodWorkoutsCard(
          workouts: moodList([(1, 2)]),
          today: moodToday,
          onTap: (e) => tapped.add(e.workoutId),
        ),
        textScale: scale,
      );

      expect(find.text('Not great'), findsOneWidget);
      await tester.tap(
        find.bySemanticsLabel('Push day, Mon 21 Dec, Not great'),
      );
      expect(tapped, hasLength(1));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('says for each group how it stands to the usual', (tester) async {
    await _pump(
      tester,
      const MoodGroupCard(
        MoodGroup(
          kind: MoodGroupKind.timeOfDay,
          differences: [0.5, -0.5, null],
          brightest: 0,
          darkest: 1,
        ),
      ),
    );

    expect(
      find.text('Brightest in the morning, darkest at midday'),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('Morning, brighter'), findsOneWidget);
    expect(find.bySemanticsLabel('Midday, darker'), findsOneWidget);
    expect(find.bySemanticsLabel('Evening, too few'), findsOneWidget);
  });

  testWidgets('its mouths stand out on the dark card', (tester) async {
    await _pump(
      tester,
      inDark(
        const MoodGroupCard(
          MoodGroup(
            kind: MoodGroupKind.timeOfDay,
            differences: [0.5, -0.5, 0],
            brightest: 0,
            darkest: 1,
          ),
        ),
      ),
    );

    final colors = [
      for (final mouth in tester.widgetList<MouthGlyph>(
        find.byType(MouthGlyph),
      ))
        mouth.color,
    ];
    expect(colors, hasLength(3));
    for (final color in colors) {
      expect(contrastOf(color, ZColors.dark.card), greaterThan(3));
    }
    expectTextsRead(tester, find.byType(MoodGroupCard));
  });
}
