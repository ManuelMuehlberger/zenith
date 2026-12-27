import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/ui/unfold.dart';

import '../helpers/redesign_checks.dart';

void main() {
  Future<void> pump(WidgetTester tester, {required bool open, bool? calm}) =>
      pumpZ(
        tester,
        Align(
          alignment: Alignment.topCenter,
          child: ZUnfold(
            open: open,
            child: const SizedBox(height: 100, child: Text('inside')),
          ),
        ),
        calm: calm ?? false,
      );
  double height(WidgetTester tester) =>
      tester.getSize(find.byType(ZUnfold)).height;

  testWidgets('grows to its content and is gone when folded', (tester) async {
    await pump(tester, open: false);
    expect(find.text('inside'), findsNothing);
    expect(height(tester), 0);

    await pump(tester, open: true);
    await tester.pump(const Duration(milliseconds: 100));
    expect(height(tester), inExclusiveRange(0, 100));
    await tester.pumpAndSettle();
    expect(height(tester), 100);

    await pump(tester, open: false);
    await tester.pumpAndSettle();
    expect(find.text('inside'), findsNothing);
  });

  testWidgets('is there at once with reduced motion', (tester) async {
    await pump(tester, open: false, calm: true);
    await pump(tester, open: true, calm: true);
    await tester.pump();

    expect(height(tester), 100);
    expect(tester.hasRunningAnimations, isFalse);
  });
}
