import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/exercises/browser_controller.dart';
import 'package:zenith/features/exercises/filter_bar.dart';

import '../../helpers/redesign_checks.dart';
import 'exercises_harness.dart';

void main() {
  testWidgets('search, chips and equipment change the list', (tester) async {
    final controller = BrowserController(sampleStores().exercises);
    final search = TextEditingController();
    var changes = 0;
    await pumpZ(
      tester,
      ListenableBuilder(
        listenable: controller,
        builder: (context, _) => FilterBar(
          controller: controller,
          search: search,
          onChanged: () => changes++,
        ),
      ),
    );

    await tester.enterText(find.byType(TextField), 'row');
    await tap(tester, 'Back');
    await tap(tester, 'Equipment');
    await tap(tester, 'Barbell');
    expect(find.text('Barbell'), findsOneWidget);

    expect([for (final e in controller.hits) e.name], ['Barbell row']);
    expect(changes, 3);
    expect(find.bySemanticsLabel('Barbell'), findsOneWidget);
    controller.dispose();
    search.dispose();
  });
}
