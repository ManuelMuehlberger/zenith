import 'package:material_ui/material_ui.dart';

import '../../ui/surfaces.dart';

// policy: no-test-needed placeholder, covered by test/app/routes_test.dart

/// Placeholder until S11 builds the page.
class BodyWeightPage extends StatelessWidget {
  const BodyWeightPage({super.key});

  @override
  Widget build(BuildContext context) => const ZPage(
    header: ZHeader(title: 'Body weight'),
    children: [ZCard(child: Text('Placeholder for S11'))],
  );
}
