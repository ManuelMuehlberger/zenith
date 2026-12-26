import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/theme/zenith_theme.dart';
import 'package:zenith/theme/zenith_tokens.dart';

import '../helpers/redesign_checks.dart';

Widget _app({required bool calm, required TargetPlatform platform}) {
  return MaterialApp(
    theme: zenithTheme().copyWith(platform: platform),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: calm),
      child: child!,
    ),
    home: Builder(
      builder: (context) => TextButton(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const Text('second page')),
        ),
        child: const Text('open'),
      ),
    ),
  );
}

void main() {
  for (final (brightness, colors, art) in const [
    (Brightness.light, ZColors.light, ZArt.light),
    (Brightness.dark, ZColors.dark, ZArt.dark),
  ]) {
    test('the ${brightness.name} theme carries its colours, no ripple', () {
      final theme = zenithTheme(brightness);

      expect(theme.brightness, brightness);
      expect(theme.colorScheme.brightness, brightness);
      expect(theme.extension<ZColors>(), colors);
      expect(theme.extension<ZArt>(), art);
      expect(theme.scaffoldBackgroundColor, colors.page);
      expect(theme.bottomSheetTheme.backgroundColor, colors.card);
      expect(theme.textSelectionTheme.cursorColor, colors.ink);
      expect(theme.splashFactory, NoSplash.splashFactory);
      expect(theme.textTheme.bodyMedium!.fontFamily, 'Archivo');
      expect(theme.textTheme.bodyMedium!.color, colors.ink);
    });
  }

  test('is light unless told otherwise', () {
    expect(zenithTheme().extension<ZColors>(), ZColors.light);
  });

  test('the bars of the system have icons that can be seen', () {
    for (final (theme, icons) in const [
      (Brightness.light, Brightness.dark),
      (Brightness.dark, Brightness.light),
    ]) {
      final bars = zenithBars(theme);
      // An iPhone is told the brightness of the bar, Android that of the icons.
      expect(bars.statusBarBrightness, theme);
      expect(bars.statusBarIconBrightness, icons);
      expect(bars.systemNavigationBarIconBrightness, icons);
    }
  });

  testWidgets('on Android a page comes from 28 to the right and fades in', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(calm: false, platform: TargetPlatform.android),
    );
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump();

    expect(
      tester.getTopLeft(find.text('second page')).dx,
      closeTo(ZPageTransitionsBuilder.distance, 0.1),
    );
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('second page')).dx, 0);
  });

  testWidgets('with reduced motion a page shows its end state', (tester) async {
    await tester.pumpWidget(_app(calm: true, platform: TargetPlatform.android));
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump();

    expect(tester.getTopLeft(find.text('second page')).dx, 0);
  });

  testWidgets('Archivo is drawn in its wide cut', (tester) async {
    await pumpZ(tester, const Text('Achievements', style: ZText.title));

    // The width of the same words in the measurement sheet of Achievements.
    expect(tester.getSize(find.byType(Text)).width, closeTo(230.2, 1));
  });

  test('registers the licence of the font', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    registerFontLicense();
    registerFontLicense();

    final archivo = await LicenseRegistry.licenses
        .where((entry) => entry.packages.contains('Archivo'))
        .toList();

    expect(archivo, hasLength(1));
    expect(
      archivo.single.paragraphs.map((p) => p.text).join(' '),
      contains('SIL Open Font License'),
    );
  });
}
