import 'dart:async';

import 'package:logging/logging.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/routes.dart';
import '../../domain/insights.dart';
import '../../domain/profile.dart';
import '../../ui/amounts.dart';
import '../../ui/controls.dart';
import '../../ui/surfaces.dart';
import 'achievement_data.dart';
import 'medal_cards.dart';
import 'medal_sheet.dart';

final _logger = Logger('AchievementsPage');

/// Where the sheet starts before the first body weight.
const _firstBodyWeightKg = 70.0;

/// The newest medal and a card for each kind.
// policy: allow-public-api opened by its route.
class AchievementsPage extends StatelessWidget {
  const AchievementsPage({super.key});

  @override
  Widget build(BuildContext context) => AchievementsBuilder(
    builder: (context, data) {
      final newest = data.newest;
      return ZPage(
        header: const ZHeader(title: 'Achievements'),
        children: [
          if (newest != null)
            NewestCard(
              award: newest,
              onOpen: () => showMedalSheet(context, newest),
            ),
          for (final kind in AwardKind.values)
            // Without a new best there is nothing to say yet.
            if (data.onCard(kind).isNotEmpty) _card(context, data, kind),
        ],
      );
    },
  );

  Widget _card(BuildContext context, AchievementData data, AwardKind kind) {
    final next = data.next(kind);
    final needsWeight =
        kind == AwardKind.bodyWeight && next?.caption == 'Needs your weight';
    return KindCard(
      title: kind.title,
      awards: data.onCard(kind),
      all: data.more(kind),
      onAll: () => unawaited(Routes.allAchievements(context, kind)),
      onOpen: (award) => showMedalSheet(context, award),
      below: needsWeight
          ? ZButton(
              'Add body weight',
              kind: ZButtonKind.second,
              onPressed: () => unawaited(_addBodyWeight(context)),
            )
          : null,
    );
  }

  Future<void> _addBodyWeight(BuildContext context) async {
    final stores = AppScope.of(context);
    final kg = await showBodyWeightSheet(
      context,
      kg:
          stores.insights.bodyWeight(Timeframe.all).latestKg ??
          _firstBodyWeightKg,
      unit: stores.profile.profile?.unit ?? WeightUnit.kg,
    );
    if (kg == null) return;
    try {
      await stores.profile.saveBodyWeight(kg);
    } catch (error, stackTrace) {
      _logger.severe("Couldn't save the body weight", error, stackTrace);
      if (context.mounted) showZNote(context, "Couldn't save the body weight");
    }
  }
}
