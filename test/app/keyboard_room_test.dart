import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/keyboard_room.dart';

const _screen = Size(400, 800);

Future<void> _pump(WidgetTester tester) async {
  tester.view.physicalSize = _screen;
  tester.view.devicePixelRatio = 1;
  tester.view.viewPadding = const FakeViewPadding(bottom: 24);
  tester.view.padding = const FakeViewPadding(bottom: 24);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      builder: (context, child) => KeyboardRoom(child: child!),
      home: const Scaffold(
        body: Column(
          children: [
            TextField(),
            Expanded(child: SizedBox.expand(key: Key('rest'))),
          ],
        ),
      ),
    ),
  );
}

Future<void> _keyboard(WidgetTester tester, double height) async {
  tester.view.viewInsets = FakeViewPadding(bottom: height);
  tester.view.padding = FakeViewPadding(bottom: height > 0 ? 0 : 24);
  await tester.pump();
}

void _comeBack(WidgetTester tester) {
  for (final state in const [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(state);
  }
}

void main() {
  double end(WidgetTester tester) =>
      tester.getRect(find.byKey(const Key('rest'))).bottom;
  double inset(WidgetTester tester) =>
      MediaQuery.paddingOf(tester.element(find.byType(Scaffold))).bottom;

  testWidgets('the keyboard of another app takes no room', (tester) async {
    await _pump(tester);

    await _keyboard(tester, 300);

    expect(end(tester), _screen.height);
    expect(inset(tester), 24);
  });

  testWidgets('its own keyboard has its room until it is gone', (tester) async {
    await _pump(tester);
    await tester.tap(find.byType(TextField));
    await _keyboard(tester, 300);
    expect(end(tester), 500);

    // On its way down the page follows it.
    FocusManager.instance.primaryFocus!.unfocus();
    await tester.pump();
    await _keyboard(tester, 120);
    expect(end(tester), 680);

    await _keyboard(tester, 0);
    await _keyboard(tester, 300);
    expect(end(tester), _screen.height);
  });

  testWidgets('back from another app only a field in use counts', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(find.byType(TextField));
    await _keyboard(tester, 300);
    FocusManager.instance.primaryFocus!.unfocus();
    await tester.pump();

    _comeBack(tester);
    await tester.pump();
    expect(end(tester), _screen.height);

    await tester.tap(find.byType(TextField));
    await tester.pump();
    expect(end(tester), 500);
    _comeBack(tester);
    await tester.pump();
    expect(end(tester), 500);
  });
}
