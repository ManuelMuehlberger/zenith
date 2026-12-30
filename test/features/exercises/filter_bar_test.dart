import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/exercises/browser_controller.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/features/exercises/filter_bar.dart';
import 'package:zenith/ui/controls.dart';
import 'package:zenith/ui/muscle_tiles.dart';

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
          shape: FigureShape.female,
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

  testWidgets('the pictures of a muscle, closed it names the part', (
    tester,
  ) async {
    final controller = BrowserController(sampleStores().exercises);
    final search = TextEditingController();
    final semantics = tester.ensureSemantics();
    await pumpZ(
      tester,
      ListenableBuilder(
        listenable: controller,
        builder: (context, _) => FilterBar(
          controller: controller,
          search: search,
          onChanged: () {},
          shape: FigureShape.male,
        ),
      ),
    );
    Future<void> tapChip(String label) async {
      final chip = find.widgetWithText(ZChip, label);
      await tester.ensureVisible(chip);
      await tester.tap(chip);
      await tester.pumpAndSettle();
    }

    expect(find.byType(ZMuscleTiles), findsNothing);
    await tapChip('Back');
    expect(find.byType(ZMuscleTiles), findsOneWidget);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Back')),
      isSemantics(label: 'Back', hasExpandedState: true, isExpanded: true),
    );

    await tap(tester, 'Lats');
    expect(find.widgetWithText(ZChip, 'Back'), findsOneWidget);
    await tapChip('Back');
    expect(find.byType(ZMuscleTiles), findsNothing);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Back, lats')),
      isSemantics(hasExpandedState: true, isExpanded: false),
    );
    await tapChip('Back, lats');
    expect(find.byType(ZMuscleTiles), findsOneWidget);

    // A muscle that is not split has neither arrow nor pictures.
    await tapChip('Biceps');
    expect(find.byType(ZMuscleTiles), findsNothing);
    expect(controller.part, isNull);
    semantics.dispose();
    controller.dispose();
    search.dispose();
  });
}
