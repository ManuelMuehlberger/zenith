import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/cover_spec.dart';
import 'package:zenith/features/home/deck_card.dart';
import 'package:zenith/features/home/home_data.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/cover.dart';

import '../../helpers/dark.dart';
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

  testWidgets('puts the amount below the name with large text', (tester) async {
    DeckWorkout named(List<CardRow> rows) => DeckWorkout(
      name: 'Push day',
      cover: const CoverSpec(style: CoverStyle.rings, color: CoverColor.night),
      rows: rows,
    );
    await pumpZ(
      tester,
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final rows in const [
                [(name: 'Incline dumbbell press', amount: '3 × 10')],
                [
                  (name: 'Running', amount: '20 min'),
                  (name: 'Overhead press', amount: '3 × 8'),
                ],
              ])
                SizedBox(
                  width: 292,
                  child: DeckCard(
                    workout: named(rows),
                    onOpen: () {},
                    onStart: () {},
                  ),
                ),
            ],
          ),
        ),
      ),
      size: const Size(360, 780),
      textScale: 2,
    );

    expect(tester.takeException(), isNull);
    final name = tester.renderObject<RenderParagraph>(
      find.text('Incline dumbbell press'),
    );
    expect(name.didExceedMaxLines, isFalse);
    expect(
      tester.getRect(find.text('3 × 10')).top,
      greaterThanOrEqualTo(
        tester.getRect(find.text('Incline dumbbell press')).bottom,
      ),
    );
    expect(
      tester.getSize(find.byType(DeckCard).first).height,
      tester.getSize(find.byType(DeckCard).last).height,
    );
  });

  /// The number of lines of a name, after checking that no word is broken.
  int lines(WidgetTester tester, String name) {
    final text = tester.renderObject<RenderParagraph>(find.text(name));
    double top(TextSelection part) =>
        text.getBoxesForSelection(part).single.top;
    final tops = <double>{};
    for (final word in RegExp(r'\S+').allMatches(name)) {
      final boxes = text.getBoxesForSelection(
        TextSelection(baseOffset: word.start, extentOffset: word.end),
      );
      expect({for (final box in boxes) box.top}, hasLength(1));
      tops.add(
        top(
          TextSelection(baseOffset: word.start, extentOffset: word.start + 1),
        ),
      );
    }
    return tops.length;
  }

  for (final (width, scale) in [(390.0, 1.0), (320.0, 1.0), (320.0, 2.0)]) {
    testWidgets('names keep their words at $width, text $scale', (
      tester,
    ) async {
      const long = 'Posterior conditioning';
      const single = 'Conditioning';
      DeckWorkout named(String name) => DeckWorkout(
        name: name,
        cover: const CoverSpec(
          style: CoverStyle.rings,
          color: CoverColor.night,
          exercises: [],
        ),
        rows: const [(name: 'Running', amount: '20 min')],
        footer: 'About 35 min',
      );
      await pumpZ(
        tester,
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final name in [single, long])
                  SizedBox(
                    // What the deck gives a card.
                    width: width - 68,
                    child: DeckCard(
                      workout: named(name),
                      onOpen: () {},
                      onStart: () {},
                    ),
                  ),
              ],
            ),
          ),
        ),
        size: Size(width, 780),
        textScale: scale,
      );

      expect(tester.takeException(), isNull);
      expect(lines(tester, single), 1);
      expect(lines(tester, long), 2);
      expect(
        tester.getRect(find.text(single)).right,
        lessThanOrEqualTo(tester.getRect(find.byType(WorkoutCover).first).left),
      );
      expect(
        tester.getSize(find.byType(DeckCard).first).height,
        tester.getSize(find.byType(DeckCard).last).height,
      );
    });
  }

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

  testWidgets('its button is black on orange and white elsewhere in dark', (
    tester,
  ) async {
    for (final color in CoverColor.values) {
      final workout = DeckWorkout(
        name: 'Push day',
        cover: CoverSpec(
          style: CoverStyle.rings,
          color: color,
          exercises: const [],
        ),
        rows: const [(name: 'Bench press', amount: '4 × 8')],
      );
      await pumpZ(tester, inDark(card(workout)));

      final z = ZColors.dark;
      expect(groundsOf(tester, find.text('Start workout')), [
        color == CoverColor.orange ? z.onPaper : z.paper,
      ], reason: '$color');
      expectTextsRead(tester, find.byType(DeckCard));
    }
  });
}
