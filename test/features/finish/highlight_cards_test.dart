import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/features/finish/finish_page.dart';
import 'package:zenith/features/finish/highlight_cards.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/ui/charts.dart';
import 'package:zenith/ui/medals.dart';

import '../../helpers/dark.dart';
import '../../helpers/redesign_checks.dart';
import 'finish_harness.dart';

GoalDiscs _discs(WidgetTester tester) =>
    tester.widget<GoalDiscs>(find.byType(GoalDiscs));

void main() {
  testWidgets('several new bests name the largest and count the rest', (
    tester,
  ) async {
    await Finishing.pump(
      tester,
      prepare: heavier({'Bench press': 90, 'Overhead press': 45}),
    );

    expect(find.text('Bench press'), findsWidgets);
    expect(find.text('and 1 more'), findsOneWidget);
    final look = tester.widget<Medal>(find.byType(Medal)).look;
    expect(look.number, '90');
    // The sample has earlier new bests of it, each with a ring.
    expect(look.lobes, greaterThan(MedalLook.newBest('90', count: 1).lobes));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a new best is shown in the unit of the profile', (tester) async {
    await Finishing.pump(
      tester,
      prepare: (stores) =>
          stores.profile.save(const Profile(name: 'Alex', unit: WeightUnit.lb)),
    );

    expect(find.bySemanticsLabel(RegExp(r'^New best, .* lb$')), findsOneWidget);
    expect(find.text('lb lifted'), findsOneWidget);
  });

  testWidgets('without a new best the week is wide, the goal reached', (
    tester,
  ) async {
    await Finishing.pump(
      tester,
      prepare: (stores) async {
        await workoutsThisWeek(1)(stores);
        final bench = stores.session.current!.exercises.first;
        for (final set in bench.sets) {
          await stores.session.correctSet(
            bench.id,
            set.id,
            const SetEntry.strength(reps: 8, kg: 50),
          );
        }
      },
    );

    expect(find.text('New best'), findsNothing);
    expect(find.text('Weekly goal reached'), findsOneWidget);
    expect(tester.getSize(find.byType(WeekCard)).width, 366);
    expect(_discs(tester).done, 3);
  });

  testWidgets('above the goal it counts the workouts', (tester) async {
    await Finishing.pump(tester, prepare: workoutsThisWeek(2));

    expect(find.text('4 workouts'), findsOneWidget);
    expect(find.text('Weekly goal reached'), findsOneWidget);
    expect(_discs(tester).done, 4);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the new disc drops in once', (tester) async {
    await Finishing.pump(tester, settle: false);
    expect(_discs(tester).done, 1);

    // Just before the cover has moved, and then on.
    for (var i = 0; i < 16; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    for (var i = 0; i < 40 && _discs(tester).landing == null; i++) {
      await tester.pump(const Duration(milliseconds: 25));
    }
    expect((_discs(tester).done, _discs(tester).landing), (2, 1));

    await tester.pumpAndSettle();
    expect((_discs(tester).done, _discs(tester).landing), (2, null));
  });

  testWidgets('large text stacks the tiles', (tester) async {
    await Finishing.pump(tester, textScale: 1.3);

    final best = tester.getRect(find.text('New best'));
    final week = tester.getRect(find.text('This week'));
    expect(week.top, greaterThan(best.bottom));
  });

  testWidgets('a tile is read as one', (tester) async {
    await Finishing.pump(tester);
    final semantics = tester.ensureSemantics();

    expect(
      find.bySemanticsLabel('This week\n2 of 3\nworkouts'),
      findsOneWidget,
    );
    semantics.dispose();
    await expectAccessibleTargets(tester);
  });

  testWidgets('a tap on the tile turns its medal, saving nothing', (
    tester,
  ) async {
    final page = await Finishing.pump(
      tester,
      prepare: heavier({'Bench press': 90, 'Overhead press': 45}),
    );
    final saved = page.stores.history.workouts.length;
    final semantics = tester.ensureSemantics();

    await page.tap('New best, Bench press, and 1 more, 90 kg');

    final medal = tester.widget<TurningMedal>(find.byType(TurningMedal));
    expect(medal.look.number, '90');
    expect(medal.before, isNotNull);
    expect(find.text('90 kg'), findsOneWidget);
    expect(find.textContaining('new bests since'), findsOneWidget);
    await page.tap('Done');
    expect(find.byType(TurningMedal), findsNothing);
    expect(find.byType(FinishPage), findsOneWidget);
    expect(page.stores.history.workouts.length, saved);
    expect(page.stores.session.current, isNotNull);
    semantics.dispose();
  });

  testWidgets('the first workout opens its medal too', (tester) async {
    final page = await Finishing.pump(
      tester,
      variant: SampleVariant.firstDay,
      prepare: (stores) async {
        await stores.session.startEmpty();
        await stores.session.addExercise(stores.exercises.all.first);
        await stores.session.logSet(
          stores.session.current!.exercises.single.id,
          const SetEntry.strength(reps: 8, kg: 40),
        );
      },
      size: const Size(360, 780),
      textScale: 2,
    );
    final semantics = tester.ensureSemantics();

    await page.tap('First workout, Well done');

    expect(find.byType(TurningMedal), findsOneWidget);
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('a best with added weight has a plus', (tester) async {
    await Finishing.pump(tester, prepare: weightedPullUps);

    expect(find.bySemanticsLabel(RegExp(r', \+12\.5 kg$')), findsOneWidget);
  });

  testWidgets('the medal stands on its colour, dim on dark', (tester) async {
    setPhoneDark(tester);
    await Finishing.pump(tester);

    final card = tester.widget<Container>(
      find
          .ancestor(of: find.byType(Medal), matching: find.byType(Container))
          .first,
    );
    expect(
      (card.decoration! as BoxDecoration).gradient!.colors,
      MedalGround.peach.colorsIn(MedalTones.dark),
    );
  });
}
