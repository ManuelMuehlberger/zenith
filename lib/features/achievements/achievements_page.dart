import 'package:material_ui/material_ui.dart';

import '../../ui/surfaces.dart';

// policy: no-test-needed placeholder, covered by test/app/routes_test.dart

/// Placeholder until S14 builds the page.
class AchievementsPage extends StatelessWidget {
  const AchievementsPage({super.key});

  @override
  Widget build(BuildContext context) => const ZPage(
    header: ZHeader(title: 'Achievements'),
    children: [ZCard(child: Text('Placeholder for S14'))],
  );
}
