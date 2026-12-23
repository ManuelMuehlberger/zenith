import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/features/home/deck_card.dart';
import 'package:zenith/features/home/home_data.dart';
import 'package:zenith/ui/training.dart';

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
      unit: WeightUnit.kg,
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

    expect(find.byType(BarbellView), findsOneWidget);
    await tester.tap(find.text('Start workout'));
    expect((opened, started), (0, 1));
    await tester.tap(find.text('Bench press, 62.5 kg'));
    expect((opened, started), (1, 1));
    await expectAccessibleTargets(tester);
  });

  testWidgets('a workout never done lists its exercises', (tester) async {
    final workout = HomeData.read(sample(SampleVariant.firstDay)).deck.first;
    await pumpZ(tester, card(workout));

    expect(find.byType(BarbellView), findsNothing);
    expect(find.text('4 exercises, 13 sets'), findsOneWidget);
  });

  testWidgets('a running workout offers to continue', (tester) async {
    final workout = HomeData.read(sample(SampleVariant.running)).deck.first;
    await pumpZ(tester, card(workout));

    expect(find.text('Continue workout'), findsOneWidget);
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
