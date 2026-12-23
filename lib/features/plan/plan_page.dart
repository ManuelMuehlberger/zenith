import 'package:material_ui/material_ui.dart';

import '../../ui/surfaces.dart';

// policy: no-test-needed placeholder, covered by test/app/routes_test.dart

/// Placeholder until S4 builds the page.
class PlanPage extends StatelessWidget {
  const PlanPage({this.planId, super.key});
  final String? planId;
  @override
  Widget build(BuildContext context) => ZPage(
    header: const ZHeader(title: 'Workout'),
    children: [
      const ZCard(child: Text('Placeholder for S4')),
      ZCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [Text('planId: $planId')],
        ),
      ),
    ],
  );
}
