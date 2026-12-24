import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/insights/card_entrance.dart';

import '../../helpers/redesign_checks.dart';

const _card = SizedBox(key: Key('card'), width: 100, height: 100);

Future<void> _pump(
  WidgetTester tester,
  int round, {
  int index = 0,
  bool calm = false,
}) => pumpZ(
  tester,
  CardEntrance(round: round, index: index, child: _card),
  calm: calm,
);

double _opacity(WidgetTester tester) => tester
    .widget<Opacity>(
      find.descendant(
        of: find.byType(CardEntrance),
        matching: find.byType(Opacity),
      ),
    )
    .opacity;

void main() {
  testWidgets('stands still at first', (tester) async {
    await _pump(tester, 0);

    expect(_opacity(tester), 1);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('moves in after 50 ms for each card before it', (tester) async {
    await _pump(tester, 0, index: 2);
    await _pump(tester, 1, index: 2);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 90));
    expect(_opacity(tester), 0);

    await tester.pump(const Duration(milliseconds: 100));
    expect(_opacity(tester), greaterThan(0));
    await tester.pumpAndSettle();
    expect(_opacity(tester), 1);
  });

  testWidgets('is finished by a touch', (tester) async {
    await _pump(tester, 0);
    await _pump(tester, 1);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));

    await tester.tap(find.byKey(const Key('card')), warnIfMissed: false);
    await tester.pump();

    expect(_opacity(tester), 1);
  });

  testWidgets('does not move with reduced motion', (tester) async {
    await _pump(tester, 0, calm: true);
    await _pump(tester, 1, calm: true);
    await tester.pump();

    expect(_opacity(tester), 1);
    expect(tester.hasRunningAnimations, isFalse);
  });
}
