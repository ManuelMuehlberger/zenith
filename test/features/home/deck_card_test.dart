import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/features/home/deck_card.dart';
import 'package:zenith/features/home/home_data.dart';

import '../../helpers/redesign_checks.dart';
import 'home_harness.dart';

void main() {
  Widget card(
    DeckWorkout workout, {
    VoidCallback? onOpen,
    VoidCallback? onStart,
  }) => SizedBox(
    width: 322,
    height: 320,
    child: DeckCard(
      workout: workout,
      onOpen: onOpen ?? () {},
      onStart: onStart ?? () {},
    ),
  );

  testWidgets('the card opens, its button starts', (tester) async {
    var opened = 0;
    var started = 0;
    final workout = HomeData.read(sample()).deck.first;
    await pumpZ(
      tester,
      card(workout, onOpen: () => opened++, onStart: () => started++),
    );

    expect(find.text('4 × 8'), findsOneWidget);
    expect(find.text('and 1 more, about 50 min'), findsOneWidget);
    await tester.tap(find.text('Start workout'));
    expect((opened, started), (0, 1));
    await tester.tap(find.text('Bench press'));
    expect((opened, started), (1, 1));
    await expectAccessibleTargets(tester);
  });

  testWidgets('cardio and bodyweight show time and reps', (tester) async {
    const workout = DeckWorkout(
      name: 'Conditioning',
      cover: CoverSpec(
        style: CoverStyle.rings,
        color: CoverColor.night,
        exercises: [],
      ),
      rows: [
        (name: 'Running', amount: '20 min'),
        (name: 'Pull-up', amount: '3 × 10'),
      ],
      footer: 'About 35 min',
    );
    await pumpZ(tester, card(workout));

    expect(find.text('20 min'), findsOneWidget);
    expect(find.text('About 35 min'), findsOneWidget);
  });

  testWidgets('a running workout offers to continue', (tester) async {
    final workout = HomeData.read(sample(SampleVariant.running)).deck.first;
    await pumpZ(tester, card(workout));

    expect(find.text('Continue workout'), findsOneWidget);
    expect(find.textContaining(' of 3 sets'), findsWidgets);
  });

  testWidgets('fits large text on a narrow screen', (tester) async {
    final workout = HomeData.read(sample()).deck.first;
    await expectFitsLargeText(
      tester,
      // As high as the deck makes it.
      SingleChildScrollView(
        child: SizedBox(
          width: 292,
          child: IntrinsicHeight(
            child: DeckCard(workout: workout, onOpen: () {}, onStart: () {}),
          ),
        ),
      ),
    );
  });

  testWidgets('the empty workout is one button', (tester) async {
    var taps = 0;
    await pumpZ(
      tester,
      SizedBox(
        width: EmptyWorkoutCard.width,
        height: 240,
        child: EmptyWorkoutCard(onTap: () => taps++),
      ),
    );
    await tester.tap(find.bySemanticsLabel('Empty workout'));

    expect(taps, 1);
    await expectAccessibleTargets(tester);
  });
}
