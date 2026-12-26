import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/features/running/best_views.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/medals/turning_medal.dart';

import '../../helpers/contrast.dart';
import '../../helpers/dark.dart';
import '../../helpers/medals.dart';
import 'new_best_harness.dart';
import 'running_harness.dart';

TurningMedal _medal(WidgetTester tester) =>
    tester.widget(find.byType(TurningMedal));

void main() {
  forgetMedalsAfterEach();

  testWidgets('the break shows what was beaten and since when', (tester) async {
    await logBench(tester);

    expect(find.text('New best'), findsOneWidget);
    expect(find.text('62.5 kg × 8'), findsWidgets);
    expect(find.text('+2.5 kg since 9 Dec'), findsOneWidget);
    expect(_medal(tester).before!.number, '60');
    expect(_medal(tester).look.number, '62.5');
  });

  testWidgets('on dark "New best" can be read on the card', (tester) async {
    setPhoneDark(tester);
    await Running.pump(tester, prepare: startPushDay);
    await drawMedals(tester);

    final line = tester.widget<Text>(find.text('New best'));
    expect(
      contrastOf(line.style!.color!, ZColors.dark.training),
      greaterThanOrEqualTo(4.5),
    );
  });

  testWidgets('the medal does not enter again after a sheet', (tester) async {
    final page = await logBench(tester);
    await page.tap('+30 s');
    expect(_medal(tester).entrance, isTrue);

    await page.tap('Change the next set');
    expect(find.byType(TurningMedal), findsNothing);
    await page.tap('Done');
    await drawMedals(tester);

    expect(_medal(tester).entrance, isFalse);
  });

  testWidgets('the new best is announced once', (tester) async {
    final page = await logBench(tester);
    await page.tap('+30 s');

    expect(tester.takeAnnouncements().map((a) => a.message), [
      'New best, 62.5 kg',
    ]);
  });

  testWidgets('after the last set of an exercise it is named', (tester) async {
    final page = await logBench(tester, kg: 60);
    for (var i = 2; i < 4; i++) {
      await page.tap('Skip');
      await page.tap('Log set $i');
    }
    await page.tap('Skip');
    await turnWeight(tester, 62.5);
    await page.tap('Log set 4');
    await drawMedals(tester);

    expect(find.text('Bench press, 62.5 kg × 8'), findsOneWidget);
  });

  testWidgets('a drag on the medal does not roll the window', (tester) async {
    final page = await logBench(tester);
    final before = page.openName;

    await tester.drag(find.byType(TurningMedal), const Offset(0, -300));
    await tester.pumpAndSettle();

    expect(page.openName, before);
    expect(find.byType(TurningMedal), findsOneWidget);
  });

  testWidgets('a low window makes the medal smaller or leaves it out', (
    tester,
  ) async {
    await logBench(tester, size: const Size(390, 500));
    expect(_medal(tester).size, inInclusiveRange(96, 175));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a very low window has no medal', (tester) async {
    await logBench(tester, size: const Size(390, 440));

    expect(find.byType(BreakMedal), findsNothing);
    expect(find.text('Skip'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('nothing overflows with 200% text', (tester) async {
    await logBench(tester, size: const Size(360, 800), textScale: 2);

    expect(tester.takeException(), isNull);
  });

  test('a time without weight is not named', () {
    const words = BestWords(set: '10 kg × 8', line: '10 kg × 8');

    expect(words.lines.length, 2);
  });
}
