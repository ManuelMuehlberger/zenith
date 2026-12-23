import 'package:material_ui/material_ui.dart';

import '../../ui/surfaces.dart';

// policy: no-test-needed placeholder, covered by test/app/routes_test.dart

/// Placeholder until S5 builds the page.
class ExercisePickerPage extends StatelessWidget {
  const ExercisePickerPage({this.single = false, super.key});
  final bool single;
  @override
  Widget build(BuildContext context) => ZPage(
    header: const ZHeader(title: 'Add exercises'),
    children: [
      const ZCard(child: Text('Placeholder for S5')),
      ZCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [Text('single: $single')],
        ),
      ),
    ],
  );
}
