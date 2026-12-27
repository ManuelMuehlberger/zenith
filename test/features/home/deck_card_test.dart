import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/ui/dashes.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/cover_spec.dart';
import 'package:zenith/domain/session.dart';
import 'package:zenith/domain/stores.dart';
import 'package:zenith/features/home/deck_art.dart';
import 'package:zenith/features/home/deck_card.dart';
import 'package:zenith/features/home/home_data.dart';
import 'package:zenith/features/home/home_deck.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/features/home/plan_hold_sheet.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/card_art/next_set.dart';
import 'package:zenith/ui/cover.dart';
import 'package:zenith/ui/icons.dart';

import '../../helpers/dark.dart';
import '../../helpers/redesign_checks.dart';
import 'home_harness.dart';

void main() {
  Widget card(
    DeckWorkout workout, {
    VoidCallback? onOpen,
    VoidCallback? onAction,
    Clock? now,
    PlanActions? held,
  }) => SizedBox(
    width: 322,
    height: 320,
    child: DeckCard(
      workout: workout,
      onOpen: onOpen ?? () {},
      onAction: onAction ?? () {},
      now: now ?? () => today,
      held: held,
    ),
  );

  Future<void> showList(WidgetTester tester) async {
    final button = find.bySemanticsLabel('Show the exercises');
    while (button.evaluate().isNotEmpty) {
      await tester.ensureVisible(button.first);
      await tester.tap(button.first);
      await tester.pumpAndSettle();
    }
  }

  testWidgets('held, it shows what can be done with its workout', (
    tester,
  ) async {
    var opened = 0;
    var deleted = 0;
    final workout = HomeData.read(sample()).deck.first;
    await pumpZ(
      tester,
      card(
        workout,
        onOpen: () => opened++,
        held: (edit: () {}, delete: () => deleted++),
      ),
    );
    await tester.longPressAt(
      tester.getTopLeft(find.byType(DeckCard)) + const Offset(60, 130),
    );
    await tester.pumpAndSettle();
    expect(opened, 0);
    await tester.tap(find.text('Delete workout'));
    await tester.pumpAndSettle();
    expect(deleted, 1);
  });

  testWidgets('the card opens, its button starts', (tester) async {
    var opened = 0;
    var started = 0;
    final workout = HomeData.read(sample()).deck.first;
    await pumpZ(
      tester,
      card(workout, onOpen: () => opened++, onAction: () => started++),
    );
    expect(find.text('Bench press'), findsNothing);
    await showList(tester);

    expect(find.text('4 × 8'), findsOneWidget);
    expect(find.text('and 1 more, about 50 min'), findsOneWidget);
    await tester.tap(find.text('Start workout'));
    expect((opened, started), (0, 1));
    await tester.tap(find.text('Bench press'));
    expect((opened, started), (1, 1));
    await expectAccessibleTargets(tester);

    // The picture comes back in its place.
    await tester.tap(find.bySemanticsLabel('Hide the exercises'));
    await tester.pumpAndSettle();
    expect(find.text('Bench press'), findsNothing);
    await expectAccessibleTargets(tester);
  });

  testWidgets('another workout in its place starts with the picture', (
    tester,
  ) async {
    final deck = HomeData.read(sample()).deck;
    await pumpZ(tester, card(deck.first));
    await showList(tester);
    // Read again, it stays open.
    await pumpZ(tester, card(HomeData.read(sample()).deck.first));
    expect(find.text('Bench press'), findsOneWidget);
    await pumpZ(tester, card(deck[1]));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Show the exercises'), findsOneWidget);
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
    await showList(tester);

    expect(find.text('20 min'), findsOneWidget);
    expect(find.text('About 35 min'), findsOneWidget);
  });

  testWidgets('a running workout offers to continue', (tester) async {
    final workout = HomeData.read(sample(SampleVariant.running)).deck.first;
    await pumpZ(tester, card(workout));

    expect(find.text('Continue workout'), findsOneWidget);
    await showList(tester);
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
            child: DeckCard(
              workout: workout,
              onOpen: () {},
              onAction: () {},
              now: () => today,
            ),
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
                    onAction: () {},
                    now: () => today,
                  ),
                ),
            ],
          ),
        ),
      ),
      size: const Size(360, 780),
      textScale: 2,
    );
    await showList(tester);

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
                      onAction: () {},
                      now: () => today,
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
        lessThanOrEqualTo(tester.getRect(find.byType(DeckCard).first).right),
      );
      expect(
        tester.getSize(find.byType(DeckCard).first).height,
        tester.getSize(find.byType(DeckCard).last).height,
      );
    });
  }

  testWidgets('while resting the cover sinks, then the next set is up', (
    tester,
  ) async {
    var time = today;
    final workout = DeckWorkout(
      name: 'Overhead press',
      note: 'Set 2 of 3, 50 kg × 8',
      cover: const CoverSpec(
        style: CoverStyle.braid,
        color: CoverColor.night,
        exercises: [
          CoverExercise(family: CoverFamily.shoulders, sets: 3, firstReps: 8),
        ],
      ),
      action: DeckAction.resume,
      moment: NextSetMoment(
        const NextSet(family: CoverFamily.shoulders, done: 1, sets: 3),
        rest: RestTimer(
          startedAt: today,
          endsAt: today.add(const Duration(seconds: 4)),
        ),
      ),
    );
    await pumpZ(tester, card(workout, now: () => time));
    double? left() => tester.widget<DeckArt>(find.byType(DeckArt)).restLeft;
    expect(left(), 1);
    expect(find.text('Then set 2 of 3, 50 kg × 8'), findsOneWidget);
    // Without exercises there is nothing to show in place of the picture.
    expect(find.bySemanticsLabel('Show the exercises'), findsNothing);

    time = today.add(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 1));
    expect(left(), 0.5);
    time = today.add(const Duration(seconds: 4));
    await tester.pump(const Duration(seconds: 2));
    expect(left(), isNull);
    expect(find.text('Set 2 of 3, 50 kg × 8'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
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
    expect(
      find.byWidgetPredicate((w) => w is CustomPaint && w.painter is ZDashes),
      findsOneWidget,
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
      await pumpZ(
        tester,
        inDark(KeyedSubtree(key: ValueKey(color), child: card(workout))),
      );

      final z = ZColors.dark;
      final ground = color == CoverColor.orange ? z.onPaper : z.paper;
      final list = find.byWidgetPredicate(
        (w) => w is ZGlyph && w.icon == ZIcon.list,
      );
      for (final button in [find.text('Start workout'), list]) {
        expect(groundsOf(tester, button), [ground], reason: '$color');
        // A light one keeps the colour of the card around it.
        final rims = [
          for (final box in tester.widgetList<DecoratedBox>(
            find.ancestor(of: button, matching: find.byType(DecoratedBox)),
          ))
            if (box.decoration case ShapeDecoration(:final shadows?))
              ...shadows.map((shadow) => shadow.color),
        ];
        expect(rims, [
          if (color != CoverColor.orange)
            CardTones.dark.looks[color.index].flat,
        ], reason: '$color');
      }
      expectIconsRead(tester, find.byType(DeckCard));
      expectTextsRead(tester, find.byType(DeckCard));
      await showList(tester);
      expectTextsRead(tester, find.byType(DeckCard));
    }
  });
}
