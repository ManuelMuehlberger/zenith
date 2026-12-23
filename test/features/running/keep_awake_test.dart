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

  testWidgets('waits below AllowSleep and starts when it leaves it', (
    tester,
  ) async {
    final calls = <bool>[];
    final awake = KeepAwake(
      key: GlobalKey(),
      switchLock: (on) async => calls.add(on),
      child: const SizedBox(),
    );
    await tester.pumpWidget(AllowSleep(child: awake));
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    expect(calls, isEmpty);

    await tester.pumpWidget(Center(child: awake));
    expect(calls, [true]);

    await tester.pumpWidget(const SizedBox());
    expect(calls, [true, false]);
  });

  testWidgets('stays on while another page still keeps it on', (tester) async {
    final calls = <bool>[];
    Widget awake(String name) => KeepAwake(
      key: ValueKey(name),
      switchLock: (on) async => calls.add(on),
      child: const SizedBox(),
    );
    // The page that is left is still there while the next one opens.
    await tester.pumpWidget(Column(children: [awake('old')]));
    await tester.pumpWidget(Column(children: [awake('old'), awake('new')]));
    await tester.pumpWidget(Column(children: [awake('new')]));
    expect(calls, isNot(contains(false)));

    await tester.pumpWidget(const SizedBox());
    expect(calls.last, false);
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
