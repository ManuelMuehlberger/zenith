import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../ui/awards.dart';

/// Reads the medals again after each change.
// policy: allow-public-api both achievements pages listen with it.
class AchievementsBuilder extends StatelessWidget {
  const AchievementsBuilder({required this.builder, super.key});
  final Widget Function(BuildContext context, AchievementData data) builder;

  @override
  Widget build(BuildContext context) {
    final stores = AppScope.of(context);
    return ListenableBuilder(
      // The profile has the unit and the weekly goal.
      listenable: Listenable.merge([stores.insights, stores.profile]),
      builder: (context, _) => builder(context, AchievementData.read(stores)),
    );
  }
}
