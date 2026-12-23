import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/screens/app_wrapper.dart';
import 'package:zenith/theme/app_theme.dart';
import 'package:zenith/widgets/settings/settings_data_section.dart';

void main() {
  testWidgets('a successful import rebuilds the app without a restart', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(body: SettingsDataSection(importData: () async => true)),
      ),
    );

    await tester.tap(find.text('Import Data'));
    await tester.pumpAndSettle();
    expect(find.text('Import Successful'), findsOneWidget);
    expect(find.textContaining('restart'), findsNothing);

    await tester.tap(find.text('OK'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.byType(AppWrapper), findsOneWidget);
    expect(find.byType(SettingsDataSection), findsNothing);
  });
}
