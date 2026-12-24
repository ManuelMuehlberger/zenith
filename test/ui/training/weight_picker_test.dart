import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/theme/zenith_theme.dart';
import 'package:zenith/ui/training.dart';

void main() {
  Future<void> show(
    WidgetTester tester,
    Equipment equipment,
    List<double> picked,
  ) => tester.pumpWidget(
    MaterialApp(
      theme: zenithTheme(),
      home: Scaffold(
        body: ZWeightPicker(
          equipment: equipment,
          kg: 60,
          unit: WeightUnit.kg,
          onChanged: picked.add,
        ),
      ),
    ),
  );

  testWidgets('a barbell has the bar with plate buttons', (tester) async {
    await show(tester, Equipment.barbell, []);

    expect(find.byType(BarbellPicker), findsOneWidget);
    expect(find.byType(ZRuler), findsNothing);
  });

  testWidgets('everything else has the ruler, in kilograms', (tester) async {
    final picked = <double>[];
    await show(tester, Equipment.machine, picked);

    expect(tester.widget<ZRuler>(find.byType(ZRuler)).value, 60);
    await tester.drag(find.byType(ZRuler), const Offset(-60, 0));
    await tester.pumpAndSettle();

    expect(picked.last, greaterThan(60));
  });
}
