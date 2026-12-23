import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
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
  test('the theme carries the colours and has no ripple', () {
    final theme = zenithTheme();

    expect(theme.extension<ZColors>(), ZColors.light);
    expect(theme.scaffoldBackgroundColor, ZColors.light.page);
    expect(theme.splashFactory, NoSplash.splashFactory);
    expect(theme.textTheme.bodyMedium!.fontFamily, 'Archivo');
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
