import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/card_route.dart';
import 'package:zenith/ui/card_flight.dart';

import '../helpers/redesign_checks.dart';

const _flying = Key('flying');

Widget _page(BuildContext context) => ListView(
  children: [
    CardLanding(
      tag: 'a',
      flight: (context, at, face) => SizedBox(key: _flying, child: face.words),
      child: const SizedBox(height: 400, child: Text('landed')),
    ),
    const BelowCard(child: Text('below')),
  ],
);

Future<void> _pump(
  WidgetTester tester, {
  bool calm = false,
  double textScale = 1,
}) => pumpZ(
  tester,
  Builder(
    builder: (context) => CardFace(
      tag: 'a',
      words: const Text('words'),
      child: TextButton(
        onPressed: () => unawaited(
          Navigator.of(context).push(CardRoute<void>(builder: _page)),
        ),
        child: const Text('open'),
      ),
    ),
  ),
  calm: calm,
  textScale: textScale,
);

double _below(WidgetTester tester) => tester
    .widget<Opacity>(
      find.descendant(
        of: find.byType(BelowCard),
        matching: find.byType(Opacity),
      ),
    )
    .opacity;

void main() {
  testWidgets('the card flies, then what is below it appears', (tester) async {
    await _pump(tester);
    final start = tester.getRect(find.byType(CardFace));

    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.byKey(_flying), findsOneWidget);
    expect(find.text('words'), findsOneWidget);
    expect(
      (tester.getCenter(find.byKey(_flying)) - start.center).distance,
      lessThan(60),
    );
    expect(_below(tester), 0);

    await tester.pumpAndSettle();
    expect(find.byKey(_flying), findsNothing);
    expect(find.text('landed'), findsOneWidget);
    expect(_below(tester), 1);
    expect(CardRoute.holds(tester.element(find.text('landed'))), isTrue);
  });

  testWidgets('flies back into the card', (tester) async {
    await _pump(tester);
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    Navigator.of(tester.element(find.text('landed'))).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byKey(_flying), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('open'), findsOneWidget);
    expect(find.text('landed'), findsNothing);
  });

  testWidgets('the swipe back of an iPhone moves the page, not the card', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    final finger = await tester.startGesture(const Offset(5, 500));
    await finger.moveBy(const Offset(120, 0));
    await tester.pump();
    await finger.moveBy(const Offset(60, 0));
    await tester.pump();
    expect(find.byKey(_flying), findsNothing);
    expect(tester.getTopLeft(find.text('landed')).dx, greaterThan(50));
    expect(_below(tester), 1);

    await finger.moveBy(const Offset(180, 0));
    await finger.up();
    await tester.pumpAndSettle();
    expect(find.text('landed'), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  for (final (name, calm, scale) in [
    ('reduced motion', true, 1.0),
    ('large text', false, 1.5),
  ]) {
    testWidgets('nothing flies with $name', (tester) async {
      await _pump(tester, calm: calm, textScale: scale);
      expect(CardFace.flies(tester.element(find.byType(CardFace))), isFalse);

      await tester.tap(find.text('open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(_flying), findsNothing);
      await tester.pumpAndSettle();
      expect(find.text('landed'), findsOneWidget);
    });
  }

  testWidgets('what is below a card is just there on another route', (
    tester,
  ) async {
    await pumpZ(tester, const BelowCard(child: Text('below')));
    expect(
      find.descendant(
        of: find.byType(BelowCard),
        matching: find.byType(Opacity),
      ),
      findsNothing,
    );
  });
}
