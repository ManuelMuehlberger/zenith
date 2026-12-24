import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/features/achievements/achievements_page.dart';

import '../scene.dart';

Future<void> _medal(WidgetTester tester) async {
  await tester.tap(find.bySemanticsLabel(RegExp('^Front squat, new best')));
  await tester.pumpAndSettle();
}

const achievementsScenes = <Scene>[
  Scene('achievements', page: AchievementsPage.new),
  Scene('achievements--medal', page: AchievementsPage.new, act: _medal),
];
