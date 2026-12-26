// The checks every component and screen package has to pass, one call each,
// with the pumping they need.
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/zenith_app.dart';
import 'package:zenith/domain/stores.dart';
import 'package:zenith/theme/zenith_theme.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/controls.dart';

/// The width and height of the reference pictures.
const referenceSize = Size(390, 844);

var _fontsLoaded = false;

/// Loads Archivo, so that text has its real size instead of the test font.
Future<void> loadZenithFonts() async {
  if (_fontsLoaded) return;
  _fontsLoaded = true;
  // Read synchronously: inside testWidgets, real file reads never finish.
  final bytes = File('assets/fonts/Archivo[wdth,wght].ttf').readAsBytesSync();
  final loader = FontLoader('Archivo')
    ..addFont(Future.value(ByteData.sublistView(bytes)));
  await loader.load();
}

/// Shows [child] in the app: a page as it is, a component in the middle of a
/// scaffold. With [stores] the routes and `AppScope` work, and the appearance is
/// theirs instead of [dark]. A second call with another [dark] is a change of
/// appearance while the app runs, which has to settle.
Future<void> pumpZ(
  WidgetTester tester,
  Widget child, {
  AppStores? stores,
  Size size = referenceSize,
  double textScale = 1,
  bool calm = false,
  bool dark = false,
}) async {
  // Outside the fake clock, so that the font is there before the first frame.
  await tester.runAsync(loadZenithFonts);
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      FakeAccessibilityFeatures(disableAnimations: calm);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  await tester.pumpWidget(
    stores == null
        ? MaterialApp(
            theme: zenithTheme(dark ? Brightness.dark : Brightness.light),
            home: Scaffold(body: Center(child: child)),
          )
        : ZenithApp(
            stores: stores,
            home: Material(child: child),
          ),
  );
}

/// Every tap target is at least 44 × 44 (SZ1) and has a label (AX1).
Future<void> expectAccessibleTargets(WidgetTester tester) async {
  final semantics = tester.ensureSemantics();
  await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
  await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  semantics.dispose();
}

/// Nothing overflows with 200% text on a 360 wide screen (AX5).
Future<void> expectFitsLargeText(
  WidgetTester tester,
  Widget child, {
  AppStores? stores,
}) async {
  await pumpZ(
    tester,
    child,
    stores: stores,
    size: const Size(360, 780),
    textScale: 2,
  );
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

/// With reduced motion the end state is there at once (MO2).
Future<void> expectStillWhenCalm(
  WidgetTester tester,
  Widget child, {
  AppStores? stores,
}) async {
  await pumpZ(tester, child, stores: stores, calm: true);
  await tester.pump();
  expect(tester.hasRunningAnimations, isFalse);
}

/// Discarding looks the same everywhere (BT9): quiet, with red text that reads
/// well on the sheet.
void expectDiscardButton(WidgetTester tester, String label) {
  final button = tester.widget<ZButton>(find.widgetWithText(ZButton, label));
  expect((button.kind, button.danger), (ZButtonKind.quiet, true));
  final text = tester.widget<Text>(
    find.descendant(of: find.byWidget(button), matching: find.text(label)),
  );
  final z = tester.element(find.byWidget(button)).z;
  final light = z.card.computeLuminance();
  final dark = text.style!.color!.computeLuminance();
  expect(text.style!.color, z.danger);
  expect((light + 0.05) / (dark + 0.05), greaterThanOrEqualTo(4.5));
}
