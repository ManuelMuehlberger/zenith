import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/running/keep_awake.dart';

void main() {
  testWidgets('keeps the screen on while it is shown', (tester) async {
    final calls = <bool>[];
    await tester.pumpWidget(
      KeepAwake(
        switchLock: (on) async => calls.add(on),
        child: const SizedBox(),
      ),
    );
    expect(calls, [true]);

    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    expect(calls, [true, true]);

    await tester.pumpWidget(const SizedBox());
    expect(calls, [true, true, false]);
  });

  testWidgets('goes on when the system refuses', (tester) async {
    await tester.pumpWidget(
      KeepAwake(
        switchLock: (_) async => throw StateError('refused'),
        child: const SizedBox(),
      ),
    );

    expect(tester.takeException(), isNull);
  });
}
