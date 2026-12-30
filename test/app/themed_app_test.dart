import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/themed_app.dart';
import 'package:zenith/domain/appearance.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/theme/zenith_theme.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/close_layer.dart';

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
  for (final (set, shown) in const [(1.3, 1.3), (1.95, 1.95), (3.1, 2.0)]) {
    testWidgets('a text size of $set shows as $shown, also over the page', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = set;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await _show(tester, Appearance.light, Brightness.light);
      double scaleAt(Finder finder) =>
          MediaQuery.textScalerOf(tester.element(finder)).scale(10) / 10;
      final page = tester.element(find.byKey(_page));

      expect(scaleAt(find.byKey(_page)), closeTo(shown, 0.001));
      unawaited(
        showDialog<void>(context: page, builder: (_) => const Text('dialog')),
      );
      unawaited(
        showModalBottomSheet<void>(
          context: page,
          builder: (_) => const Text('sheet'),
        ),
      );
      await tester.pumpAndSettle();

      expect(scaleAt(find.text('dialog')), closeTo(shown, 0.001));
      expect(scaleAt(find.text('sheet')), closeTo(shown, 0.001));
    });
  }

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

  testWidgets('a layer opens over what has none of its own', (tester) async {
    var closed = 0;
    await tester.pumpWidget(
      ThemedApp(
        appearance: Appearance.light,
        home: CloseLayerPortal(
          open: true,
          onClose: () => closed++,
          builder: (_) =>
              const Positioned(top: 0, left: 0, child: Text('over')),
          child: const SizedBox(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('over'), findsOneWidget);
    await tester.tapAt(const Offset(200, 300));
    expect(closed, 1);
  });

  testWidgets('follows the phone while it runs', (tester) async {
    await _show(tester, Appearance.automatic, Brightness.light);

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pump();

    expect(tester.element(find.byKey(_page)).z, ZColors.dark);
  });

  testWidgets('paints the ground of the buttons of Android', (tester) async {
    Finder strip(ZColors colors) => find.byWidgetPredicate(
      (widget) =>
          widget is ColoredBox &&
          widget.color == colors.page.withValues(alpha: 0.8),
    );
    void inset(double height) => tester.view.viewPadding = FakeViewPadding(
      bottom: height * tester.view.devicePixelRatio,
    );
    addTearDown(tester.view.resetViewPadding);

    inset(48);
    await _show(tester, Appearance.dark, Brightness.light);
    expect(tester.getSize(strip(ZColors.dark)).height, 48);

    await _show(tester, Appearance.light, Brightness.light);
    expect(strip(ZColors.dark), findsNothing);
    expect(strip(ZColors.light), findsOneWidget);

    // The line for gestures, and iPhones.
    inset(24);
    await tester.pump();
    expect(strip(ZColors.light), findsNothing);
    inset(48);
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await _show(tester, Appearance.light, Brightness.dark);
    expect(strip(ZColors.light), findsNothing);
    debugDefaultTargetPlatformOverride = null;
  });
}
