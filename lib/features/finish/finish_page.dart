import 'package:material_ui/material_ui.dart';

import '../../ui/surfaces.dart';

// policy: no-test-needed placeholder, covered by test/app/routes_test.dart

/// Placeholder until S2 builds the page.
class FinishPage extends StatelessWidget {
  const FinishPage({super.key});

  @override
  Widget build(BuildContext context) => const ZPage(
    header: ZHeader(title: 'Finish'),
    children: [ZCard(child: Text('Placeholder for S2'))],
  );
}
