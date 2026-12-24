import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/features/own_exercise/own_exercise_page.dart';

import '../../helpers/redesign_checks.dart';

SampleStores sampleStores([SampleVariant variant = SampleVariant.full]) =>
    SampleStores(variant: variant, now: () => DateTime(2026, 12, 22, 18));

/// Shows the form, by default tall enough for all of it.
Future<SampleStores> pumpForm(
  WidgetTester tester, {
  OwnExercisePage page = const OwnExercisePage(),
  SampleStores? stores,
  Size size = const Size(390, 1500),
}) async {
  final shown = stores ?? sampleStores();
  await pumpZ(tester, page, stores: shown, size: size);
  await tester.pumpAndSettle();
  return shown;
}

/// Taps the control that is read out as [label].
Future<void> tap(WidgetTester tester, String label) async {
  await tester.tap(find.bySemanticsLabel(label).first);
  await tester.pumpAndSettle();
}

/// Chooses a muscle on the figure as a screen reader does: the middle of the
/// box around one muscle can lie on another.
Future<void> tapMuscle(WidgetTester tester, String label) async {
  tester.semantics.tap(find.semantics.byLabel(label).first);
  await tester.pumpAndSettle();
}

Future<void> type(WidgetTester tester, String name) async {
  await tester.enterText(find.byType(TextField).first, name);
  await tester.pumpAndSettle();
}
