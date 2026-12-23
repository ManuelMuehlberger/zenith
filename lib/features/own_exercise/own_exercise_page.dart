import 'package:material_ui/material_ui.dart';

import '../../ui/surfaces.dart';

// policy: no-test-needed placeholder, covered by test/app/routes_test.dart

/// Placeholder until S6 builds the page.
class OwnExercisePage extends StatelessWidget {
  const OwnExercisePage({this.name = '', this.editId, super.key});
  final String name;
  final String? editId;
  @override
  Widget build(BuildContext context) => ZPage(
    header: const ZHeader(title: 'Own exercise'),
    children: [
      const ZCard(child: Text('Placeholder for S6')),
      ZCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [Text('name: $name'), Text('editId: $editId')],
        ),
      ),
    ],
  );
}
