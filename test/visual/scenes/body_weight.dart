import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/app_state.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/features/body_weight/body_weight_page.dart';

import '../scene.dart';

Widget _page() => const BodyWeightPage();

/// The picture shows four weeks.
Future<void> _weeks(WidgetTester tester) async {
  AppState.of(tester.element(find.byType(Scaffold).first)).timeframe.value =
      Timeframe.weeks4;
  await tester.pumpAndSettle();
}

const bodyWeightScenes = <Scene>[
  Scene('body-weight', page: _page, act: _weeks),
];
