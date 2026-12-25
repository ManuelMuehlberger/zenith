import 'package:material_ui/material_ui.dart';

import '../../ui/awards.dart';
import '../../ui/surfaces.dart';
import 'achievements_builder.dart';
import 'medal_grid.dart';

/// Every reached medal of one kind, newest first, and the open one last.
// policy: allow-public-api opened by its route.
class AllMedalsPage extends StatelessWidget {
  const AllMedalsPage({required this.kind, super.key});
  final AwardKind kind;

  @override
  Widget build(BuildContext context) => AchievementsBuilder(
    builder: (context, data) {
      final awards = [...data.reached(kind), ?data.next(kind)];
      return ZPage.oneCard(
        header: ZHeader(title: kind.title),
        children: [
          for (final row in MedalGrid.rows(context, awards))
            MedalGrid(
              awards: row,
              onOpen: (award) => showMedalSheet(context, award),
            ),
        ],
      );
    },
  );
}
