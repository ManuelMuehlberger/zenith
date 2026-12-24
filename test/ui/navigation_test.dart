import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/icons.dart';
import 'package:zenith/ui/navigation.dart';

import '../helpers/redesign_checks.dart';

/// The tab bar at the bottom of a screen with [safe] points kept clear.
Widget atBottom(Widget bar, {double safe = 0}) => Builder(
  builder: (context) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(padding: EdgeInsets.only(bottom: safe)),
    child: Align(alignment: Alignment.bottomCenter, child: bar),
  ),
);

void main() {
  testWidgets('reports every tap, also on the current tab', (tester) async {
    final tapped = <ZTab>[];
    await pumpZ(tester, ZTabBar(selected: ZTab.home, onSelected: tapped.add));

    await tester.tap(find.text('Insights'));
    await tester.tap(find.text('Home'));

    expect(tapped, [ZTab.insights, ZTab.home]);
    await expectAccessibleTargets(tester);
  });

  testWidgets('has no line under the running bar', (tester) async {
    BoxBorder? line() {
      final bar = find.descendant(
        of: find.byType(ZTabBar),
        matching: find.byType(Container),
      );
      final box = tester.widget<Container>(bar.first).decoration!;
      return (box as BoxDecoration).border;
    }

    await pumpZ(tester, ZTabBar(selected: ZTab.home, onSelected: (_) {}));
    expect(line(), isNotNull);
    await pumpZ(
      tester,
      ZTabBar(selected: ZTab.home, onSelected: (_) {}, joined: true),
    );
    expect(line(), isNull);
  });

  testWidgets('announces the selected tab', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpZ(tester, ZTabBar(selected: ZTab.workouts, onSelected: (_) {}));

    expect(
      tester.getSemantics(find.bySemanticsLabel('Workouts')),
      isSemantics(isButton: true, isSelected: true, hasTapAction: true),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Home')),
      isSemantics(isButton: true, isSelected: false),
    );
    semantics.dispose();
  });

  testWidgets('puts a black pill of 60 by 32 behind the selected icon', (
    tester,
  ) async {
    await pumpZ(tester, ZTabBar(selected: ZTab.home, onSelected: (_) {}));

    final pill = find
        .ancestor(
          of: find.byType(ZGlyph).first,
          matching: find.byType(Container),
        )
        .first;
    expect(tester.getSize(pill), const Size(60, 32));
    final bar = tester.getTopLeft(find.byType(ZTabBar));
    expect(tester.getTopLeft(pill) - bar, const Offset(35, 11));
    final decoration =
        tester.widget<Container>(pill).decoration! as ShapeDecoration;
    expect(decoration.color, ZColors.light.selected);
  });

  for (final safe in [0.0, 24.0, 34.0]) {
    testWidgets('keeps clear of a safe area of $safe', (tester) async {
      await pumpZ(
        tester,
        atBottom(
          ZTabBar(selected: ZTab.home, onSelected: (_) {}),
          safe: safe,
        ),
      );

      final bar = tester.getRect(find.byType(ZTabBar));
      expect(bar.bottom, 844);
      expect(bar.height, safe == 0 ? 80 : closeTo(63.25 + safe, 0.5));
      expect(
        tester.getRect(find.text('Home')).bottom,
        lessThanOrEqualTo(844 - safe),
      );
    });
  }

  testWidgets('grows with large text without breaking a word', (tester) async {
    await expectFitsLargeText(
      tester,
      atBottom(ZTabBar(selected: ZTab.home, onSelected: (_) {})),
    );

    expect(
      tester.getSize(find.text('Workouts')).height,
      tester.getSize(find.text('Home')).height,
    );
  });

  testWidgets('works with the keyboard and shrinks while pressed', (
    tester,
  ) async {
    final tapped = <ZTab>[];
    await pumpZ(tester, ZTabBar(selected: ZTab.home, onSelected: tapped.add));

    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    addTearDown(
      () => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();

    expect(tapped, [ZTab.home]);

    final press = await tester.press(find.text('Insights'));
    await tester.pumpAndSettle();
    final scales = tester
        .widgetList<AnimatedScale>(find.byType(AnimatedScale))
        .map((s) => s.scale);
    expect(scales, [1, 1, 0.95]);
    await press.up();
  });
}
