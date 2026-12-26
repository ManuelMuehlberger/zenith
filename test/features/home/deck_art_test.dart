import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/features/home/deck_art.dart';
import 'package:zenith/features/home/home_deck.dart';
import 'package:zenith/ui/card_art/card_art.dart';
import 'package:zenith/ui/card_art/next_set.dart';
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
