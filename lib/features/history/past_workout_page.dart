import 'package:material_ui/material_ui.dart';

import '../../ui/surfaces.dart';

// policy: no-test-needed placeholder, covered by test/app/routes_test.dart

/// Placeholder until S12 builds the page.
class PastWorkoutPage extends StatelessWidget {
  const PastWorkoutPage({required this.id, super.key});
  final String id;
  @override
  Widget build(BuildContext context) => ZPage(
    header: const ZHeader(title: 'Past workout'),
    children: [
      const ZCard(child: Text('Placeholder for S12')),
      ZCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [Text('id: $id')],
        ),
      ),
    ],
  );
}
