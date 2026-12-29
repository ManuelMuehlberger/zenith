import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/app_state.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/history.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/lifted_report.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/features/weight_lifted/lifted_card.dart';
import 'package:zenith/features/weight_lifted/lifted_scene.dart';
import 'package:zenith/features/weight_lifted/weight_lifted_page.dart';

import '../../helpers/lifted.dart';
import '../../helpers/redesign_checks.dart';

LiftedScene liftedScene(
  Timeframe frame,
  List<PastWorkout> history, {
  double width = 366,
  double scale = 1,
  WeightUnit unit = WeightUnit.kg,
}) => LiftedScene(
  liftedOf(frame, history),
  width: width,
  scaler: TextScaler.linear(scale),
  unit: unit,
);

final liftedMonths = [
  for (var ago = 0; ago < 150; ago += 5)
    lifted(ago, {bench: 200, squat: 300 - ago.toDouble()}),
];

Future<void> pumpLifted(
  WidgetTester tester, {
  SampleVariant variant = SampleVariant.full,
  Size size = const Size(390, 844),
  double textScale = 1,
  bool calm = false,
}) async {
  await pumpZ(
    tester,
    const WeightLiftedPage(),
    stores: SampleStores(variant: variant, now: () => liftedToday),
    size: size,
    textScale: textScale,
    calm: calm,
  );
  await tester.pumpAndSettle();
}

void chooseFrame(WidgetTester tester, Timeframe frame) =>
    AppState.of(tester.element(find.byType(WeightLiftedPage))).timeframe.value =
        frame;

LiftedReport reportOf(WidgetTester tester) =>
    tester.widget<LiftedCard>(find.byType(LiftedCard)).report;

Offset onCard(WidgetTester tester, double x, double y) =>
    tester.getTopLeft(find.byType(LiftedCard)) + Offset(x, y);
