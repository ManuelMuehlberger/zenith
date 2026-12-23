import 'package:material_ui/material_ui.dart';

import '../../ui/surfaces.dart';

// policy: no-test-needed placeholder, covered by test/app/routes_test.dart

/// Placeholder until S1 builds the page.
class RunningWorkoutPage extends StatelessWidget {
  const RunningWorkoutPage({super.key});

  @override
  Widget build(BuildContext context) => const ZPage(
    header: ZHeader(title: 'Running workout'),
    children: [ZCard(child: Text('Placeholder for S1'))],
  );
}
