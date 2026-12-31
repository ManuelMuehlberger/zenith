import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/icons.dart';
import 'package:zenith/ui/navigation.dart';

import '../../helpers/redesign_checks.dart';

/// Where the header of a tab page has it.
Widget header(ValueChanged<Timeframe> onChanged) => Align(
  alignment: Alignment.topRight,
  child: Padding(
    padding: const EdgeInsets.fromLTRB(0, 10, 12, 0),
    child: ZTimeframeButton(value: Timeframe.days7, onChanged: onChanged),
  ),
);

/// The white shape around the choices.
Finder pill() => find
    .ancestor(
      of: find.byType(SingleChildScrollView),
      matching: find.byType(Container),
    )
    .first;

Future<void> open(WidgetTester tester) async {
  await tester.tap(find.text('7d'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('opens to the left to 304 with a slight overshoot', (
    tester,
  ) async {
    await pumpZ(tester, header((_) {}));
    expect(tester.getSize(find.byType(ZTimeframeButton)), const Size(48, 48));

    await tester.tap(find.text('7d'));
    await tester.pump();
    var widest = 0.0;
    for (var ms = 0; ms < 320; ms += 20) {
      await tester.pump(const Duration(milliseconds: 20));
      final width = tester.getSize(pill()).width;
      if (width > widest) widest = width;
    }
    await tester.pumpAndSettle();

    expect(widest, inExclusiveRange(304, 320));
    expect(tester.getRect(pill()), const Rect.fromLTWH(74, 10, 304, 48));
    expect(tester.getSize(find.bySemanticsLabel('7 days')), const Size(74, 48));
    expect(
      tester.getSize(find.bySemanticsLabel('4 weeks')),
      const Size(82, 48),
    );
    expect(
      tester.getSize(find.bySemanticsLabel('6 months')),
      const Size(92, 48),
    );
    expect(tester.getSize(find.bySemanticsLabel('All')), const Size(56, 48));
    await expectAccessibleTargets(tester);
  });

  testWidgets('a choice closes it and is reported', (tester) async {
    Timeframe? chosen;
    await pumpZ(tester, header((frame) => chosen = frame));
    await open(tester);

    await tester.tap(find.text('4 weeks'));
    await tester.pumpAndSettle();

    expect(chosen, Timeframe.weeks4);
    expect(find.text('4 weeks'), findsNothing);
    expect(find.text('7d'), findsOneWidget);
  });

  testWidgets('a tap or a swipe anywhere else closes it', (tester) async {
    Timeframe? chosen;
    await pumpZ(tester, header((frame) => chosen = frame));

    await open(tester);
    await tester.tapAt(const Offset(20, 600));
    await tester.pumpAndSettle();
    expect(find.text('4 weeks'), findsNothing);

    await open(tester);
    await tester.dragFrom(const Offset(1, 400), const Offset(200, 0));
    await tester.pumpAndSettle();
    expect(find.text('4 weeks'), findsNothing);
    expect(chosen, isNull);
  });

  testWidgets('the back gesture closes it and keeps the page', (tester) async {
    await pumpZ(tester, header((_) {}));
    await open(tester);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('4 weeks'), findsNothing);
    expect(find.text('7d'), findsOneWidget);
  });

  testWidgets('the escape key closes it', (tester) async {
    await pumpZ(tester, header((_) {}));
    await open(tester);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    expect(find.text('4 weeks'), findsNothing);
  });

  testWidgets('names the circle and the selected choice', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpZ(tester, header((_) {}));
    expect(
      find.bySemanticsLabel('Timeframe, now 7 days. Change it'),
      findsOneWidget,
    );

    await open(tester);

    expect(
      tester.getSemantics(find.bySemanticsLabel('7 days')),
      isSemantics(isButton: true, isSelected: true),
    );
    expect(find.bySemanticsLabel('Close the timeframe'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets(
    'hides the page from screen readers where it keeps the choices',
    (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpZ(
        tester,
        Stack(children: [const Text('The page'), header((_) {})]),
      );
      await open(tester);

      final labels = <String>[];
      bool read(SemanticsNode node) {
        labels.add(node.label);
        node.visitChildren(read);
        return true;
      }

      final view = tester.binding.renderViews.first;
      read(view.owner!.semanticsOwner!.rootSemanticsNode!);
      expect(labels, containsAll(['Close the timeframe', '7 days', 'All']));
      // Android loses the choices with the page they belong to.
      expect(
        labels.contains('The page'),
        defaultTargetPlatform == TargetPlatform.android,
      );
      semantics.dispose();
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );

  testWidgets('hides the header title beside it', (tester) async {
    await pumpZ(tester, header((_) {}));
    await open(tester);

    final veil = find.byWidgetPredicate(
      (w) => w is ColoredBox && w.color == ZColors.light.page,
    );
    expect(tester.getRect(veil), const Rect.fromLTWH(0, 0, 98, 68));
  });

  testWidgets('switches at once with reduced motion', (tester) async {
    await pumpZ(tester, header((_) {}), calm: true);

    await tester.tap(find.text('7d'));
    await tester.pump();
    await tester.pump();
    expect(tester.getSize(pill()).width, 304);
    expect(tester.hasRunningAnimations, isFalse);

    await tester.tapAt(const Offset(20, 600));
    await tester.pump();
    expect(find.text('4 weeks'), findsNothing);
  });

  testWidgets('gets wider and higher for large text', (tester) async {
    await expectFitsLargeText(tester, header((_) {}));
    await open(tester);

    expect(tester.takeException(), isNull);
    final shape = tester.getRect(pill());
    expect(shape.left, greaterThanOrEqualTo(12));
    expect(shape.width, greaterThan(304));
    expect(shape.height, greaterThan(48));
  });

  testWidgets('offers only the given choices, as wide as they are', (
    tester,
  ) async {
    await pumpZ(
      tester,
      Align(
        alignment: Alignment.topRight,
        child: ZTimeframeButton(
          value: Timeframe.all,
          choices: const [Timeframe.days7, Timeframe.all],
          onChanged: (_) {},
        ),
      ),
    );

    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();

    expect(tester.getSize(pill()).width, 130);
    expect(find.bySemanticsLabel('4 weeks'), findsNothing);
    expect(tester.getSize(find.bySemanticsLabel('All')), const Size(56, 48));
  });

  testWidgets('compact opens two by two from its corner', (tester) async {
    final semantics = tester.ensureSemantics();
    Timeframe? chosen;
    Widget button() => Align(
      alignment: Alignment.topRight,
      child: ZTimeframeButton(
        value: Timeframe.months6,
        untrained: const {Timeframe.days7},
        compact: true,
        onChanged: (frame) => chosen = frame,
      ),
    );
    final square = find
        .ancestor(
          of: find.byType(OverflowBox),
          matching: find.byType(Container),
        )
        .first;
    await pumpZ(tester, button());
    final circle = tester.getRect(find.byType(ZTimeframeButton));
    await tester.tap(find.text('6m'));
    await tester.pumpAndSettle();

    final shape = tester.getRect(square);
    expect(shape.size, const Size(108, 108));
    expect(shape.topRight, circle.topRight);
    final box = tester.widget<Container>(square).decoration! as BoxDecoration;
    expect(box.borderRadius, BorderRadius.circular(29));
    Rect of(String label) => tester.getRect(find.bySemanticsLabel(label));
    final places = {
      '7 days, nothing trained': const Offset(4, 4),
      '4 weeks': const Offset(56, 4),
      '6 months': const Offset(4, 56),
      'All': const Offset(56, 56),
    };
    for (final MapEntry(key: label, value: place) in places.entries) {
      expect(of(label), (shape.topLeft + place) & const Size(48, 48));
    }
    expect(
      find.byWidgetPredicate(
        (w) => w is ColoredBox && w.color == ZColors.light.page,
      ),
      findsNothing,
    );
    // Without a workout it is grey and cannot be chosen.
    final off = find.bySemanticsLabel('7 days, nothing trained');
    expect(
      tester.getSemantics(off),
      isSemantics(hasEnabledState: true, isEnabled: false),
    );
    expect(
      tester.widget<Text>(find.text('7d')).style!.color,
      ZColors.light.inkSoft.withValues(alpha: 0.5),
    );
    await tester.tap(find.text('7d'));
    await tester.pumpAndSettle();
    expect(chosen, isNull);
    // It stays open, until a choice or a tap elsewhere.
    await tester.tap(find.text('4w'));
    await tester.pumpAndSettle();
    expect(chosen, Timeframe.weeks4);
    expect(find.text('4w'), findsNothing);

    await tester.tap(find.text('6m'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('4w'), findsNothing);
    await tester.tap(find.text('6m'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(20, 600));
    await tester.pumpAndSettle();
    expect(find.text('4w'), findsNothing);
    semantics.dispose();
  });

  testWidgets('compact circles grow with large text', (tester) async {
    await pumpZ(
      tester,
      Align(
        alignment: Alignment.topRight,
        child: ZTimeframeButton(
          value: Timeframe.all,
          compact: true,
          onChanged: (_) {},
        ),
      ),
      textScale: 2,
    );
    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(
      tester.getSize(find.byType(OverflowBox)).width,
      closeTo(2 * 62.4 + 12, 0.01),
    );
  });

  group('with views', () {
    final chosen = <String>[];
    Widget button({Alignment at = Alignment.topRight}) => Align(
      alignment: at,
      child: ZTimeframeButton(
        value: Timeframe.months6,
        compact: true,
        views: [
          ZTimeframeView(
            label: 'Reps',
            selected: false,
            onChosen: () => chosen.add('reps'),
          ),
          ZTimeframeView(
            label: 'Weight',
            short: 'kg',
            selected: true,
            onChosen: () => chosen.add('kg'),
          ),
        ],
        onChanged: (frame) => chosen.add(frame.short),
      ),
    );
    final square = find
        .ancestor(
          of: find.byType(OverflowBox),
          matching: find.byType(Container),
        )
        .first;
    setUp(chosen.clear);

    testWidgets('shows dots, and the views below the timeframes', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpZ(tester, button());
      expect(find.text('6m'), findsNothing);
      expect(tester.widget<ZGlyph>(find.byType(ZGlyph)).icon, ZIcon.more);
      final circle = tester.getRect(find.byType(ZTimeframeButton));
      await tester.tap(
        find.bySemanticsLabel('Chart options, now 6 months and weight'),
      );
      await tester.pumpAndSettle();

      final shape = tester.getRect(square);
      expect(shape.size, const Size(108, 169));
      expect(shape.topRight, circle.topRight);
      Rect of(String label) => tester.getRect(find.bySemanticsLabel(label));
      const circleSize = Size(48, 48);
      expect(of('All'), (shape.topLeft + const Offset(56, 56)) & circleSize);
      expect(of('Reps'), (shape.topLeft + const Offset(4, 117)) & circleSize);
      expect(
        of('Weight'),
        (shape.topLeft + const Offset(56, 117)) & circleSize,
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('Weight')),
        isSemantics(isButton: true, isSelected: true),
      );
      expect(find.bySemanticsLabel('Close the chart options'), findsOneWidget);
      await expectAccessibleTargets(tester);

      await tester.tap(find.text('Reps'));
      await tester.pumpAndSettle();
      expect(chosen, ['reps']);
      expect(find.text('Reps'), findsNothing);
      await tester.tap(find.byType(ZTimeframeButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text('All'));
      await tester.pumpAndSettle();
      expect(chosen, ['reps', 'All']);
      semantics.dispose();
    });

    testWidgets('its dots can be seen on an orange card in dark', (
      tester,
    ) async {
      await pumpZ(
        tester,
        IconTheme.merge(
          data: IconThemeData(color: ZColors.dark.onAccent),
          child: DefaultTextStyle.merge(
            style: TextStyle(color: ZColors.dark.onAccent),
            child: button(),
          ),
        ),
        dark: true,
      );

      expect(
        tester.widget<ZGlyph>(find.byType(ZGlyph)).color,
        ZColors.dark.ink,
      );
    });

    testWidgets('stays in sight low on the screen, also with large text', (
      tester,
    ) async {
      for (final scale in [1.0, 2.0]) {
        await pumpZ(
          tester,
          button(at: Alignment.bottomRight),
          textScale: scale,
        );
        final circle = tester.getRect(find.byType(ZTimeframeButton));
        await tester.tap(find.byType(ZTimeframeButton));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        final shape = tester.getRect(square);
        expect(shape.right, circle.right);
        expect(shape.bottom, closeTo(circle.bottom - 12, 0.01));
        await tester.tapAt(const Offset(20, 20));
        await tester.pumpAndSettle();
        expect(tester.getRect(find.byType(ZTimeframeButton)), circle);
      }
      expect(chosen, isEmpty);
    });
  });
}
