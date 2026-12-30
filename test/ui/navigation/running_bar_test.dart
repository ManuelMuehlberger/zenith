import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/navigation.dart';

import '../../helpers/contrast.dart';
import '../../helpers/redesign_checks.dart';

Widget bar({
  String title = 'Overhead press',
  Duration? rest,
  double restShare = 0,
  bool restOver = false,
  Duration? elapsed,
  VoidCallback? onTap,
  Color? tint,
}) => ZRunningBar(
  workoutName: 'Push day',
  title: title,
  subtitle: 'Set 2 of 3',
  cover: const SizedBox.square(dimension: 48),
  tint: tint ?? RunningTones.light.coverTints.first,
  rest: rest,
  restShare: restShare,
  restOver: restOver,
  elapsed: elapsed,
  onTap: onTap ?? () {},
);

/// The colours of the bar, from its top to its bottom.
List<Color> ground(WidgetTester tester) {
  final box = tester.widget<AnimatedContainer>(find.byType(AnimatedContainer));
  return (box.decoration! as BoxDecoration).gradient!.colors;
}

/// The colour at the bottom, where it meets the tab bar.
Color background(WidgetTester tester) => ground(tester).last;

/// How much of the shade of a press shows right now.
double shade(WidgetTester tester) => tester
    .widget<FadeTransition>(
      find.descendant(
        of: find.byType(AnimatedOpacity),
        matching: find.byType(FadeTransition),
      ),
    )
    .opacity
    .value;

/// Where the bar, its white and everything on it lie.
List<Rect> places(WidgetTester tester) => [
  for (final finder in [
    find.byType(ZRunningBar),
    find.byType(AnimatedContainer),
    find.byType(Row),
    find.text('Overhead press'),
    find.text('Set 2 of 3'),
  ])
    tester.getRect(finder),
];

void main() {
  for (final restOver in [false, true]) {
    testWidgets('a held finger only darkens it, rest over: $restOver', (
      tester,
    ) async {
      var taps = 0;
      await pumpZ(tester, bar(restOver: restOver, onTap: () => taps++));
      final before = places(tester);
      final color = background(tester);
      expect(shade(tester), 0);

      final finger = await tester.startGesture(
        tester.getCenter(find.byType(ZRunningBar)),
      );
      await tester.pump(kPressTimeout);
      await tester.pump(ZMotion.press);

      expect(places(tester), before);
      expect(shade(tester), 1);
      final over = tester.widget<ColoredBox>(
        find.descendant(
          of: find.byType(AnimatedOpacity),
          matching: find.byType(ColoredBox),
        ),
      );
      expect(Color.alphaBlend(over.color, color), isNot(color));

      await finger.up();
      await tester.pumpAndSettle();

      expect(shade(tester), 0);
      expect(places(tester), before);
      expect(taps, 1);
    });
  }

  testWidgets('a cancelled touch leaves it light', (tester) async {
    await pumpZ(tester, bar());
    final finger = await tester.startGesture(
      tester.getCenter(find.byType(ZRunningBar)),
    );
    await tester.pump(kPressTimeout);
    await tester.pump(ZMotion.press);

    await finger.cancel();
    await tester.pumpAndSettle();

    expect(shade(tester), 0);
  });

  testWidgets('darkens at once with reduced motion', (tester) async {
    await pumpZ(tester, bar(), calm: true);
    final finger = await tester.startGesture(
      tester.getCenter(find.byType(ZRunningBar)),
    );
    await tester.pump(kPressTimeout);
    await tester.pump();

    expect(shade(tester), 1);
    await finger.up();
    await tester.pump();
    await tester.pump();
    expect(shade(tester), 0);
  });

  testWidgets('shows the rest and its line and opens', (tester) async {
    var taps = 0;
    await pumpZ(
      tester,
      bar(
        rest: const Duration(seconds: 72),
        restShare: 0.8,
        onTap: () => taps++,
      ),
    );

    expect(find.text('1:12'), findsOneWidget);
    expect(background(tester), ZColors.light.card);
    final box = tester.widget<AnimatedContainer>(
      find.byType(AnimatedContainer),
    );
    expect((box.decoration! as BoxDecoration).boxShadow, hasLength(1));
    expect(tester.getSize(find.byType(ZRunningBar)), const Size(390, 76));
    final line = find.descendant(
      of: find.byType(AnimatedFractionallySizedBox),
      matching: find.byType(ColoredBox),
    );
    // Four fifths of the track, which keeps 20 from both sides.
    expect(tester.getSize(line.last), const Size(280, 4));
    await tester.tap(find.byType(ZRunningBar));
    expect(taps, 1);
    await expectAccessibleTargets(tester);
  });

  testWidgets('turns orange and says Go when rest is over', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpZ(tester, bar(restOver: true, rest: Duration.zero));

    expect(find.text('Go'), findsOneWidget);
    expect(background(tester), ZColors.light.accent);
    expect(find.byType(AnimatedFractionallySizedBox), findsNothing);
    expect(
      tester.getSemantics(find.byType(ZRunningBar)),
      isSemantics(
        label: 'Back to Push day',
        value: 'Rest is over',
        isButton: true,
        isLiveRegion: true,
      ),
    );
    semantics.dispose();
  });

  testWidgets('does not read the countdown', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpZ(tester, bar(rest: const Duration(seconds: 72)));

    expect(
      tester.getSemantics(find.byType(ZRunningBar)),
      isSemantics(
        label: 'Back to Push day',
        value: 'Overhead press, Set 2 of 3',
        isLiveRegion: false,
      ),
    );
    semantics.dispose();
  });

  testWidgets('shows the workout time without a rest', (tester) async {
    await pumpZ(tester, bar(elapsed: const Duration(minutes: 48, seconds: 5)));

    expect(find.text('48:05'), findsOneWidget);
    expect(find.byType(AnimatedFractionallySizedBox), findsNothing);
  });

  testWidgets('shows nothing on the right without any time', (tester) async {
    await pumpZ(tester, bar());

    expect(find.byType(Text), findsNWidgets(2));
  });

  testWidgets('fits a long name at large text', (tester) async {
    const name = 'Single-arm cable lateral raise behind the back';
    await expectFitsLargeText(
      tester,
      bar(title: name, rest: const Duration(seconds: 3599)),
    );

    expect(find.text('59:59'), findsOneWidget);
    expect(tester.widget<Text>(find.text(name)).maxLines, 2);
  });

  testWidgets('stands still with reduced motion', (tester) async {
    await expectStillWhenCalm(
      tester,
      bar(rest: const Duration(seconds: 72), restShare: 0.5),
    );
    await pumpZ(tester, bar(restOver: true), calm: true);
    await tester.pump();

    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('the tint fades into the card, orange covers it whole', (
    tester,
  ) async {
    final tint = RunningTones.light.coverTints[CoverColor.night.index];
    await pumpZ(tester, bar(tint: tint));
    expect(ground(tester), [tint, ZColors.light.card]);

    await pumpZ(tester, bar(tint: tint, restOver: true));
    await tester.pumpAndSettle();

    expect(ground(tester), [ZColors.light.accent, ZColors.light.accent]);
  });

  for (final (name, z, art, dark) in const [
    ('light', ZColors.light, ZArt.light, false),
    ('dark', ZColors.dark, ZArt.dark, true),
  ]) {
    testWidgets('its text can be read on every tint in $name', (tester) async {
      for (final color in CoverColor.values) {
        for (final (rest, over) in [
          (const Duration(seconds: 72), false),
          (null, false),
          (null, true),
        ]) {
          await pumpZ(
            tester,
            bar(
              tint: art.running.coverTints[color.index],
              rest: rest,
              restOver: over,
              elapsed: const Duration(minutes: 3),
            ),
            dark: dark,
          );
          await tester.pumpAndSettle();

          for (final text in tester.widgetList<Text>(find.byType(Text))) {
            final style = text.style!;
            // Large text needs less.
            final large = style.fontSize! >= 24;
            for (final behind in ground(tester)) {
              expect(
                contrastOf(style.color!, behind),
                greaterThanOrEqualTo(large ? 3 : 4.5),
                reason: '${text.data} on $color, over: $over',
              );
            }
          }
          expect(background(tester), over ? z.accent : z.card);
        }
      }
    });
  }
}
