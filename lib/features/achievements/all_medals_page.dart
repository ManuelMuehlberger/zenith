import 'package:material_ui/material_ui.dart';

import '../../ui/surfaces.dart';
import 'achievement_data.dart';
import 'medal_grid.dart';
import 'medal_sheet.dart';

/// Every reached medal of one kind, newest first, and the open one last.
// policy: allow-public-api opened by its route.
class AllMedalsPage extends StatelessWidget {
  const AllMedalsPage({required this.kind, super.key});
  final AwardKind kind;

  @override
  Widget build(BuildContext context) => AchievementsBuilder(
    builder: (context, data) => ZPage(
      header: ZHeader(title: kind.title),
      children: [
        ZCard(
          child: MedalGrid(
            awards: [...data.reached(kind), ?data.next(kind)],
            onOpen: (award) => showMedalSheet(context, award),
          ),
        ),
      ],
    ),
  );
}
