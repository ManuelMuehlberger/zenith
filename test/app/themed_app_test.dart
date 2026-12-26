import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/themed_app.dart';
import 'package:zenith/domain/appearance.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/theme/zenith_theme.dart';
import 'package:zenith/theme/zenith_tokens.dart';

const _page = Key('page');

Future<void> _show(
  WidgetTester tester,
  Appearance appearance,
  Brightness phone,
) async {
  tester.platformDispatcher.platformBrightnessTestValue = phone;
  addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
  await tester.pumpWidget(
    ThemedApp(
      appearance: appearance,
      home: const Scaffold(key: _page, body: TextField()),
    ),
  );
}

void main() {
  for (final (appearance, phone, expected) in const [
    (Appearance.automatic, Brightness.light, Brightness.light),
    (Appearance.automatic, Brightness.dark, Brightness.dark),
    (Appearance.light, Brightness.dark, Brightness.light),
    (Appearance.dark, Brightness.light, Brightness.dark),
  ]) {
    testWidgets('$appearance on a ${phone.name} phone is ${expected.name}', (
      tester,
    ) async {
      await _show(tester, appearance, phone);

      final context = tester.element(find.byKey(_page));
      final dark = expected == Brightness.dark;
      expect(context.z, dark ? ZColors.dark : ZColors.light);
      expect(context.art, dark ? ZArt.dark : ZArt.light);
      final bars = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
        find.byType(AnnotatedRegion<SystemUiOverlayStyle>).first,
      );
      expect(bars.value, zenithBars(expected));
      expect(
        tester
            .widget<EditableText>(find.byType(EditableText))
            .keyboardAppearance,
        expected,
      );
    });
  }

  testWidgets('follows the phone while it runs', (tester) async {
    await _show(tester, Appearance.automatic, Brightness.light);

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pump();

    expect(tester.element(find.byKey(_page)).z, ZColors.dark);
  });
}
