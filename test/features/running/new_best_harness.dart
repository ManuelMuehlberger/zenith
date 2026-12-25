import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/features/running/number_field.dart';

import '../../helpers/medals.dart';
import 'running_harness.dart';

/// Push day before its first set. The best of bench press is 60 kg of 9 Dec.
Future<void> startPushDay(SampleStores stores) async {
  await stores.session.discard();
  await stores.session.start(
    stores.plans.plans.firstWhere((plan) => plan.id == 'push-day'),
  );
}

/// Turns the weight of the card to [kg].
Future<void> turnWeight(WidgetTester tester, double kg) async {
  tester
      .widget<NumberField>(
        find
            .byWidgetPredicate((w) => w is NumberField && w.label == 'Weight')
            .first,
      )
      .onChanged(kg);
  await tester.pumpAndSettle();
}

/// The bench press card with [kg] logged, and its medals drawn.
Future<Running> logBench(
  WidgetTester tester, {
  double kg = 62.5,
  Size size = const Size(390, 1000),
  double textScale = 1,
  bool calm = false,
}) async {
  final page = await Running.pump(
    tester,
    size: size,
    textScale: textScale,
    calm: calm,
    prepare: startPushDay,
  );
  await page.tap('Bench press');
  await turnWeight(tester, kg);
  await page.tap('Log set 1');
  await drawMedals(tester);
  await tester.pumpAndSettle();
  return page;
}
