import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../domain/stores.dart';
import '../../ui/surfaces.dart';
import 'achievement_data.dart';
import 'medal_section.dart';
import 'medal_sheet.dart';

/// Records, weeks in a row and workouts as medals.
// policy: allow-public-api opened by its route.
class AchievementsPage extends StatefulWidget {
  const AchievementsPage({super.key});

  @override
  State<AchievementsPage> createState() => _AchievementsPageState();
}

class _AchievementsPageState extends State<AchievementsPage> {
  AppStores? _stores;
  Listenable? _sources;

  /// Null after a change, until the next build reads it again.
  AchievementData? _data;

  void _forget() => setState(() => _data = null);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final stores = AppScope.of(context);
    if (stores == _stores) return;
    _sources?.removeListener(_forget);
    _stores = stores;
    _data = null;
    // The profile has the unit.
    _sources = Listenable.merge([stores.insights, stores.profile])
      ..addListener(_forget);
  }

  @override
  void dispose() {
    _sources?.removeListener(_forget);
    super.dispose();
  }

  Widget _section(String title, List<Award> awards) => MedalSection(
    title: title,
    awards: awards,
    onOpen: (award) => showMedalSheet(context, award),
  );

  @override
  Widget build(BuildContext context) {
    final data = _data ??= AchievementData.read(_stores!);
    return ZPage(
      header: const ZHeader(title: 'Achievements'),
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 8),
            // Without a record there is nothing to say yet.
            if (data.records.isNotEmpty) _section('Records', data.records),
            _section('Weeks in a row', data.weeks),
            _section('Workouts', data.workouts),
          ],
        ),
      ],
    );
  }
}
