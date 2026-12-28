import 'package:zenith/theme/zenith_tokens.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/running/card_sizes.dart';

import '../../helpers/redesign_checks.dart';

Future<CardSizes> _sizes(
  WidgetTester tester, {
  double width = 358,
  double textScale = 1,
}) async {
  late CardSizes sizes;
  await pumpZ(
    tester,
    Builder(
      builder: (context) {
        sizes = CardSizes(context, cardWidth: width);
        return const SizedBox.shrink();
      },
    ),
    textScale: textScale,
  );
  return sizes;
}

void main() {
  testWidgets('with many sets the lines stand closer', (tester) async {
    final sizes = await _sizes(tester);

    expect((sizes.setLine(3), sizes.setLine(6)), (48, 42));
  });

  testWidgets('grows with the text', (tester) async {
    final usual = await _sizes(tester);
    final (line, foot) = (usual.setLine(3), usual.foot);

    final large = await _sizes(tester, textScale: 2);

    expect(large.setLine(3), greaterThanOrEqualTo(line));
    expect(large.foot, greaterThanOrEqualTo(foot));
  });

  testWidgets('puts "Last time" on its own line only when narrow', (
    tester,
  ) async {
    const goal = 'Goal 62.5 kg × 8';
    const last = 'Last time 60 kg × 8';

    expect((await _sizes(tester)).stacksGoal(goal, last), isFalse);
    final large = await _sizes(tester, textScale: 1.5);
    expect(large.stacksGoal(goal, last), isTrue);
    expect((await _sizes(tester, width: 288)).stacksGoal(goal, last), isTrue);
    expect((await _sizes(tester, width: 288)).stacksGoal(goal, null), isFalse);
  });

  testWidgets('the line about the best and the medal have their room', (
    tester,
  ) async {
    final sizes = await _sizes(tester);

    expect(sizes.title('Press', best: true), greaterThanOrEqualTo(44));
    expect(sizes.fitsSmallMedal('Press'), isTrue);
    const words = [('New best', ZText.title)];
    expect(sizes.medalPart(words, whole: '60 kg', room: 400)!.size, 176);
    expect(sizes.medalPart(words, whole: '60 kg', room: 150)!.size, 118);
    expect(sizes.medalPart(words, whole: '60 kg', room: 120), isNull);
  });

  testWidgets('the small line of a set wraps with large text', (tester) async {
    late CardSizes sizes;
    for (final scale in [1.0, 2.0]) {
      await pumpZ(
        tester,
        Builder(
          builder: (context) {
            sizes = CardSizes(context, cardWidth: 500);
            return const SizedBox.shrink();
          },
        ),
        textScale: scale,
      );
      final height = sizes.kinds(bin: true);
      expect(height, scale == 1 ? ZSize.touch : greaterThan(ZSize.touch));
      expect(sizes.kinds(bin: false), lessThanOrEqualTo(height));
    }
  });
}
