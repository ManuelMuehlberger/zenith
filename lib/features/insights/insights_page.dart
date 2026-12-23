import 'package:material_ui/material_ui.dart';

import '../../ui/surfaces.dart';

// policy: no-test-needed placeholder, covered by test/app/routes_test.dart

/// Placeholder until S8 builds the page.
class InsightsPage extends StatelessWidget {
  const InsightsPage({super.key});

  @override
  Widget build(BuildContext context) => const ZPage(
    header: ZHeader(title: 'Insights', back: false),
    children: [ZCard(child: Text('Placeholder for S8'))],
  );
}
