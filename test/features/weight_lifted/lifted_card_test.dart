import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/features/weight_lifted/lifted_card.dart';

import 'lifted_harness.dart';

void main() {
  testWidgets('a tap names a block, a second one lets it go', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpLifted(tester);
    chooseFrame(tester, Timeframe.days7);
    await tester.pumpAndSettle();
    final all = find.bySemanticsLabel(RegExp('^Weight lifted, Last 7 days'));
    expect(all, findsOneWidget);

    await tester.tapAt(onCard(tester, 80, 480));
    await tester.pumpAndSettle();
    expect(all, findsNothing);
    expect(find.bySemanticsLabel(RegExp('% of the weight')), findsOneWidget);

    await tester.tapAt(onCard(tester, 80, 480));
    await tester.pumpAndSettle();
    expect(all, findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a name below the wall chooses its row', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpLifted(tester);
    chooseFrame(tester, Timeframe.weeks4);
    await tester.pumpAndSettle();
    final foot = tester.getSize(find.byType(LiftedCard)).height - 22;
    await tester.tapAt(onCard(tester, 40, foot));
    await tester.pumpAndSettle();
    expect(
      find.bySemanticsLabel(RegExp('^Weight lifted, Legs, ')),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('a drag goes through the months', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpLifted(tester);
    chooseFrame(tester, Timeframe.months6);
    await tester.pumpAndSettle();
    final finger = await tester.startGesture(onCard(tester, 20, 560));
    await finger.moveBy(const Offset(40, 0));
    await finger.moveTo(onCard(tester, 350, 560));
    await tester.pump();
    await finger.up();
    await tester.pumpAndSettle();
    expect(
      find.bySemanticsLabel(RegExp('^Weight lifted, December 2026, ')),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('is there at once with less motion', (tester) async {
    await pumpLifted(tester, calm: true);
    chooseFrame(tester, Timeframe.months6);
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('steps through the blocks for a screen reader', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpLifted(tester);
    chooseFrame(tester, Timeframe.days7);
    await tester.pumpAndSettle();
    final card = find.bySemanticsLabel(RegExp('^Weight lifted, '));
    tester.semantics.increase(
      find.semantics.byLabel(RegExp('^Weight lifted, ')),
    );
    await tester.pumpAndSettle();
    expect(tester.getSemantics(card).label, contains('% of the weight'));
    tester.semantics.decrease(
      find.semantics.byLabel(RegExp('^Weight lifted, ')),
    );
    await tester.pumpAndSettle();
    expect(tester.getSemantics(card).label, contains('Last 7 days'));
    semantics.dispose();
  });
}
