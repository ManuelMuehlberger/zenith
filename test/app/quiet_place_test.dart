import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/app_scope.dart';
import 'package:zenith/app/quiet_place.dart';
import 'package:zenith/dev/sample_stores.dart';

void main() {
  testWidgets('it is quiet while nothing is above and nobody types', (
    tester,
  ) async {
    final stores = SampleStores();
    final backup = stores.sampleAutoBackup;
    final focus = FocusNode();
    addTearDown(focus.dispose);
    Widget app({required bool hasPage}) => AppScope(
      stores: stores,
      child: MaterialApp(
        home: hasPage
            ? QuietPlace(
                child: Material(child: TextField(focusNode: focus)),
              )
            : const SizedBox(),
      ),
    );
    await tester.pumpWidget(app(hasPage: true));
    expect(backup.isQuiet, isTrue);
    expect(backup.moments, ['becameQuiet']);

    focus.requestFocus();
    await tester.pump();
    expect(backup.isQuiet, isFalse);
    focus.unfocus();
    await tester.pump();
    expect(backup.isQuiet, isTrue);

    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator
        .push(MaterialPageRoute<void>(builder: (_) => const Text('Above')))
        .ignore();
    // At once, and not with the next frame.
    expect(backup.isQuiet, isFalse);
    await tester.pumpAndSettle();
    expect(backup.isQuiet, isFalse);
    expect(backup.moments, ['becameQuiet']);
    navigator.pop();
    await tester.pumpAndSettle();
    expect(backup.isQuiet, isTrue);
    expect(backup.moments, ['becameQuiet', 'becameQuiet']);

    await tester.pumpWidget(app(hasPage: false));
    expect(backup.isQuiet, isFalse);
  });
}
