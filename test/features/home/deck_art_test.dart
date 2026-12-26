import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/features/home/deck_art.dart';
import 'package:zenith/features/home/home_deck.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/ui/card_art/card_art.dart';
import 'package:zenith/ui/card_art/card_canvas.dart';
import 'package:zenith/ui/card_art/next_set.dart';
import 'package:zenith/ui/card_art/sea.dart';
import 'package:zenith/ui/cover.dart';

import '../../helpers/redesign_checks.dart';

const _cover = CoverSpec(
  style: CoverStyle.thread,
  color: CoverColor.night,
  exercises: [
    CoverExercise(family: CoverFamily.chest, sets: 4, firstReps: 8),
    CoverExercise(family: CoverFamily.back, sets: 3, firstReps: 8),
  ],
);
const _next = NextSet(family: CoverFamily.chest, done: 1, sets: 4);

Future<void> _pump(
  WidgetTester tester,
  DeckMoment? moment, {
  double? left,
  bool calm = false,
  double width = 322,
  bool dark = false,
}) => pumpZ(
  tester,
  SizedBox(
    width: width,
    height: 238,
    child: DeckArt(
      workout: DeckWorkout(name: 'Push day', cover: _cover, moment: moment),
      swipe: const AlwaysStoppedAnimation(0),
      restLeft: left,
    ),
  ),
  calm: calm,
  dark: dark,
);

void main() {
  final covers = find.byType(WorkoutCover);
  double middle(WidgetTester tester) =>
      tester.getCenter(covers).dy - tester.getTopLeft(find.byType(DeckArt)).dy;

  testWidgets('the own cover fills the card, or is seen close', (tester) async {
    await _pump(tester, null);
    expect(tester.widget<CardArt>(find.byType(CardArt)).spec, _cover);
    await _pump(tester, const NextSetMoment(_next));
    expect(tester.widget<CardArt>(find.byType(CardArt)).next, _next);
    expect(covers, findsNothing);
  });

  testWidgets('it sinks with the rest until it is below the sea', (
    tester,
  ) async {
    await _pump(tester, const NextSetMoment(_next), left: 1);
    final start = middle(tester);
    expect(tester.widget<WorkoutCover>(covers).spec, _cover);
    await _pump(tester, const NextSetMoment(_next), left: 0.5);
    expect(middle(tester), greaterThan(start));
    await _pump(tester, const NextSetMoment(_next), left: 0);
    final sea = tester.widget<CardSea>(find.byType(CardSea)).y;
    expect(middle(tester) - 58, greaterThan(sea));
  });

  testWidgets('after a break it rises once, at once with reduced motion', (
    tester,
  ) async {
    await _pump(tester, const ReturnMoment());
    final low = middle(tester);
    await tester.pumpAndSettle();
    final high = middle(tester);
    expect(high, lessThan(low));

    await tester.pumpWidget(const SizedBox());
    await _pump(tester, const ReturnMoment(), calm: true);
    await tester.pump();
    expect(middle(tester), high);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('its light stays below the words on every phone', (tester) async {
    // Cards on screens of 320, 390, 411 and 430.
    for (final width in [252.0, 322.0, 343.0, 362.0]) {
      final highest = <(DeckMoment, double?)>[
        (const NextSetMoment(_next), 1),
        (const ReturnMoment(), null),
      ];
      for (final (moment, left) in highest) {
        await tester.pumpWidget(const SizedBox());
        await _pump(tester, moment, left: left, width: width);
        await tester.pumpAndSettle();
        final unit = width / cardArtWidth;
        final glow = tester.widget<CardGlow>(find.byType(CardGlow));
        final top = (glow.center.dy - glow.radius - glowReach) * unit;
        // The words end 10 above the picture.
        expect(top, greaterThan(-6), reason: '$moment on $width');
        // The first two waves show above the buttons.
        final sea = tester.widget<CardSea>(find.byType(CardSea)).y * unit;
        expect(sea, lessThan(238 - 70 - 20 * unit), reason: '$width');
      }
    }
  });

  testWidgets('in dark the covers of a week lie on the dark card', (
    tester,
  ) async {
    for (final (dark, tones) in [
      (false, CardTones.light),
      (true, CardTones.dark),
    ]) {
      await tester.pumpWidget(const SizedBox());
      await _pump(
        tester,
        const WeekMoment([_cover, _cover], open: true),
        dark: dark,
      );
      final look = tones.looks[_cover.color.index];
      final circles = [
        for (final box in tester.widgetList<DecoratedBox>(
          find.descendant(
            of: find.byType(DeckArt),
            matching: find.byType(DecoratedBox),
          ),
        ))
          if (box.decoration case ShapeDecoration(
            :final color,
            shape: CircleBorder(:final side),
          ))
            (color, side),
      ];
      // The colour of the card around each cover, a line around the open one.
      expect(
        circles.map((circle) => circle.$1).nonNulls,
        everyElement(look.flat),
      );
      final lines = circles.map((circle) => circle.$2);
      expect(
        lines.where((side) => side.width > 0 && side.color == look.ink),
        hasLength(1),
      );
    }
  });

  testWidgets('the covers of a week stay inside the card', (tester) async {
    for (var count = 1; count <= 7; count++) {
      for (final open in [false, true]) {
        await _pump(
          tester,
          WeekMoment([for (var i = 0; i < count; i++) _cover], open: open),
        );
        expect(covers, findsNWidgets(count + (open ? 1 : 0)));
        final faint = find.byWidgetPredicate(
          (widget) => widget is Opacity && widget.opacity < 0.5,
        );
        expect(faint, findsNWidgets(open ? 1 : 0));
        final card = tester.getRect(find.byType(DeckArt));
        for (final cover in covers.evaluate()) {
          final area = tester.getRect(find.byWidget(cover.widget));
          expect(area.left, greaterThanOrEqualTo(card.left));
          expect(area.right, lessThanOrEqualTo(card.right));
          // Above the buttons.
          expect(area.bottom, lessThanOrEqualTo(card.bottom - 70));
        }
      }
    }
  });

  testWidgets('a wider card has a larger cover', (tester) async {
    await _pump(tester, const DoneMoment());
    expect(tester.getSize(covers).width, 148);
    await _pump(tester, const DoneMoment(), width: 161);
    expect(tester.getSize(covers).width, 74);
  });
}
