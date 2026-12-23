import 'package:material_ui/material_ui.dart';

import '../../domain/muscle.dart';
import '../../ui/surfaces.dart';

// policy: no-test-needed placeholder, covered by test/app/routes_test.dart

/// Placeholder until S10 builds the page.
class VolumePage extends StatelessWidget {
  const VolumePage({this.muscle, super.key});
  final Muscle? muscle;
  @override
  Widget build(BuildContext context) => ZPage(
    header: const ZHeader(title: 'Volume'),
    children: [
      const ZCard(child: Text('Placeholder for S10')),
      ZCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [Text('muscle: $muscle')],
        ),
      ),
    ],
  );
}
