import 'package:material_ui/material_ui.dart';

import '../../ui/surfaces.dart';

// policy: no-test-needed placeholder, covered by test/app/routes_test.dart

/// Placeholder until S9 builds the page.
class ExerciseProgressPage extends StatelessWidget {
  const ExerciseProgressPage({required this.id, super.key});
  final String id;
  @override
  Widget build(BuildContext context) => ZPage(
    header: const ZHeader(title: 'Exercise progress'),
    children: [
      const ZCard(child: Text('Placeholder for S9')),
      ZCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [Text('id: $id')],
        ),
      ),
    ],
  );
}
