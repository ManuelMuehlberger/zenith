import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/navigation.dart';

import '../../helpers/redesign_checks.dart';

Widget bar({
  String title = 'Overhead press',
  Duration? rest,
  double restShare = 0,
  bool restOver = false,
  Duration? elapsed,
  VoidCallback? onTap,
}) => ZRunningBar(
  workoutName: 'Push day',
  title: title,
  subtitle: 'Set 2 of 3',
  cover: const SizedBox.square(dimension: 48),
  rest: rest,
  restShare: restShare,
  restOver: restOver,
  elapsed: elapsed,
  onTap: onTap ?? () {},
);

Color background(WidgetTester tester) {
  final box = tester.widget<AnimatedContainer>(find.byType(AnimatedContainer));
  return (box.decoration! as BoxDecoration).color!;
}

void main() {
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
}
