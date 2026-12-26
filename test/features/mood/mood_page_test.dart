import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/app_state.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/stores.dart';
import 'package:zenith/features/history/past_workout_page.dart';
import 'package:zenith/features/mood/mood_cards.dart';
import 'package:zenith/features/mood/mood_hero.dart';
import 'package:zenith/features/mood/mood_page.dart';

import '../../helpers/dark.dart';
import '../../helpers/mood_history.dart';
import '../../helpers/redesign_checks.dart';

Future<AppStores> _pump(
  WidgetTester tester,
  List<(int, int?)> rated, {
  Timeframe frame = Timeframe.all,
  Size size = const Size(390, 2400),
  double textScale = 1,
  bool calm = false,
}) async {
  final stores = moodStores(rated);
  await pumpZ(
    tester,
    const MoodPage(),
    stores: stores,
    size: size,
    textScale: textScale,
    calm: calm,
  );
  _state(tester).timeframe.value = frame;
  await tester.pumpAndSettle();
  return stores;
}

AppState _state(WidgetTester tester) =>
    AppState.of(tester.element(find.byType(MoodPage)));

Future<void> _tap(WidgetTester tester, Pattern label) async {
  await tester.tap(find.bySemanticsLabel(label).first);
  await tester.pumpAndSettle();
}

/// The picture, which takes taps and drags.
final _picture = find.bySemanticsLabel(RegExp('^Mood over time'));

void main() {
  testWidgets('shows headline, counts, changes and groups', (tester) async {
    await _pump(tester, longMoods());

    expect(find.text('Brighter lately'), findsOneWidget);
    expect(find.text('What changed'), findsOneWidget);
    expect(find.text('By weekday'), findsOneWidget);
    expect(find.text('By time of day'), findsOneWidget);
    expect(find.byType(MoodWorkoutsCard), findsNothing);
    expect(find.textContaining('mostly'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a mood stands out on a tap and says when', (tester) async {
    await _pump(tester, longMoods());

    await _tap(tester, RegExp('^Great, '));

    expect(find.textContaining('× great'), findsOneWidget);
    expect(find.textContaining('most in '), findsOneWidget);
    await _tap(tester, 'Clear');
    expect(find.text('Brighter lately'), findsOneWidget);
  });

  testWidgets('a change lights up and lists its workouts', (tester) async {
    await _pump(tester, longMoods());

    await _tap(tester, RegExp('^Darkest stretch'));

    expect(find.byType(MoodWorkoutsCard), findsOneWidget);
    expect(find.text('What changed'), findsNothing);
    expect(find.text('Darkest stretch'), findsOneWidget);
    await _tap(tester, RegExp('^Push day, '));
    expect(find.byType(PastWorkoutPage), findsOneWidget);
  });

  testWidgets('a tap or drag on the picture picks a column', (tester) async {
    await _pump(tester, longMoods());
    final box = tester.getRect(_picture);

    await tester.tapAt(Offset(box.right - 20, box.center.dy));
    await tester.pumpAndSettle();
    expect(find.text('December 2026'), findsOneWidget);
    expect(find.byType(MoodWorkoutsCard), findsOneWidget);

    await tester.dragFrom(box.center, const Offset(-150, 0));
    await tester.pumpAndSettle();
    expect(find.text('December 2026'), findsNothing);

    await _tap(tester, 'Clear');
    expect(find.text('Brighter lately'), findsOneWidget);
  });

  testWidgets('a screen reader steps through the columns', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, longMoods());

    tester.semantics.decrease(find.semantics.byLabel(RegExp('^Mood over')));
    await tester.pumpAndSettle();

    expect(find.text('December 2026'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('lists the workouts right away under 8', (tester) async {
    await _pump(tester, [(5, 4), (3, 5), (1, 2)], frame: Timeframe.days7);

    expect(find.byType(MoodWorkoutsCard), findsOneWidget);
    expect(find.text('3 moods'), findsOneWidget);
    expect(find.text('Not great'), findsNWidgets(2));
  });

  testWidgets('says that a timeframe has no moods', (tester) async {
    await _pump(tester, [(60, 4), (50, 3)], frame: Timeframe.days7);

    expect(find.text('No moods'), findsOneWidget);
    expect(find.text('none rated in the last 7 days'), findsOneWidget);
    expect(find.byType(MoodWorkoutsCard), findsNothing);
  });

  testWidgets('says that it is the first mood', (tester) async {
    await _pump(tester, [(1, 4)]);

    expect(find.text('Your first mood'), findsOneWidget);
    expect(find.byType(MoodWorkoutsCard), findsOneWidget);
  });

  testWidgets('has no change when all moods are the same', (tester) async {
    await _pump(tester, [for (var d = 200; d >= 0; d -= 2) (d, 3)]);

    expect(find.text('What changed'), findsNothing);
    expect(find.text('Steady lately'), findsOneWidget);
    expect(find.text('Much the same'), findsNWidgets(2));
  });

  testWidgets('a new timeframe clears what was picked', (tester) async {
    await _pump(tester, longMoods());
    await _tap(tester, RegExp('^Good, '));

    await _tap(tester, 'Timeframe, now All. Change it');
    await _tap(tester, '6 months');

    expect(find.textContaining('× good'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('follows a change of the history', (tester) async {
    final stores = await _pump(tester, [(1, 4), (2, 4)]);

    (stores.history as FakeHistory).change([ratedWorkout(1, 4)]);
    await tester.pumpAndSettle();

    expect(find.text('Your first mood'), findsOneWidget);
  });

  testWidgets('mouths fly from the woven pattern on arrival', (tester) async {
    final stores = moodStores(longMoods());
    await pumpZ(tester, const MoodPage(), stores: stores);
    await tester.pump(const Duration(milliseconds: 300));

    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpAndSettle();
  });

  testWidgets('is still with reduced motion', (tester) async {
    await expectStillWhenCalm(
      tester,
      const MoodPage(),
      stores: moodStores(longMoods()),
    );
  });

  for (final width in [320.0, 360.0]) {
    testWidgets('fits large text, $width wide', (tester) async {
      await _pump(tester, longMoods(), size: Size(width, 3200), textScale: 2);

      expect(tester.takeException(), isNull);
      expect(find.byType(MoodHero), findsOneWidget);
    });
  }

  testWidgets('has large, named targets', (tester) async {
    await _pump(tester, longMoods());

    await expectAccessibleTargets(tester);
  });

  testWidgets('every word reads in dark', (tester) async {
    final stores = moodStores(longMoods());
    await pumpZ(
      tester,
      inDark(const MoodPage()),
      stores: stores,
      size: const Size(390, 2400),
      calm: true,
    );
    _state(tester).timeframe.value = Timeframe.all;
    await tester.pumpAndSettle();

    expectTextsRead(tester, find.byType(MoodPage));
  });
}
