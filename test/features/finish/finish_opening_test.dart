import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_session_store.dart';
import 'package:zenith/features/finish/finish_opening.dart';
import 'package:zenith/ui/cover.dart';

import '../../helpers/gold.dart';
import 'finish_harness.dart';

const _heavy = 'HapticFeedbackType.heavyImpact';

Finder _inOpening(Finder finder) =>
    find.descendant(of: find.byType(FinishOpening), matching: finder);

/// The cover of the card, which waits under the opening.
bool _cardCoverShown(WidgetTester tester) => tester
    .widget<Visibility>(
      find
          .ancestor(
            of: find.byType(WorkoutCover),
            matching: find.byType(Visibility),
          )
          .first,
    )
    .visible;

void main() {
  testWidgets('counts up under the cover, then hands over to the card', (
    tester,
  ) async {
    final page = await Finishing.pump(
      tester,
      size: const Size(390, 844),
      settle: false,
    );
    expect(_cardCoverShown(tester), isFalse);
    expect(_inOpening(find.text('0')), findsNWidgets(3));
    // The page has come in.
    await tester.pump(const Duration(milliseconds: 300));
    final start = tester.getTopLeft(_inOpening(find.text('Push day')));
    expect(start, const Offset(60, 446));

    // All five sets are there, and the cover has not moved yet.
    await tester.pump(const Duration(milliseconds: 800));
    expect(_inOpening(find.text('5')), findsOneWidget);
    expect(_inOpening(find.text('19')), findsOneWidget);
    expect(page.haptics, [_heavy]);
    expect(tester.getTopLeft(_inOpening(find.text('Push day'))), start);

    // Almost at the end the words are where the card has its own.
    await tester.pump(const Duration(milliseconds: 1260));
    final words = find.text('Push day');
    expect(words, findsNWidgets(2));
    expect(
      (tester.getTopLeft(words.first) - tester.getTopLeft(words.last)).distance,
      lessThan(0.5),
    );

    await tester.pumpAndSettle();
    expect(find.byType(FinishOpening), findsNothing);
    expect(_cardCoverShown(tester), isTrue);
    expect(page.haptics, [_heavy]);
  });

  testWidgets('a tap skips to the end, also on the words', (tester) async {
    final page = await Finishing.pump(tester, settle: false);
    await tester.pump(const Duration(milliseconds: 500));

    await tester.tapAt(tester.getCenter(_inOpening(find.text('Push day'))));
    await tester.pump();

    expect(find.byType(FinishOpening), findsNothing);
    expect(_cardCoverShown(tester), isTrue);
    expect(tester.hasRunningAnimations, isFalse);
    expect(page.haptics, [_heavy]);
    expect(find.text('2 of 3'), findsOneWidget);
  });

  testWidgets('asking for less motion while it plays ends it', (tester) async {
    await Finishing.pump(tester, settle: false);
    await tester.pump(const Duration(milliseconds: 500));

    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    await tester.pump();

    expect(find.byType(FinishOpening), findsNothing);
  });

  testWidgets('fits a small screen', (tester) async {
    await Finishing.pump(tester, size: const Size(320, 568), settle: false);

    final name = tester.getRect(_inOpening(find.text('Push day')));
    final sets = tester.getRect(_inOpening(find.text('sets')));
    expect(sets.top, greaterThan(name.bottom));
    expect(sets.bottom, lessThan(568));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('a great jump is named under the finished cover', (tester) async {
    await Finishing.pump(
      tester,
      size: const Size(390, 844),
      settle: false,
      prepare: (stores) async =>
          greatJump((stores.session as SampleSessionStore).data, whole: true),
    );

    await tester.pump(const Duration(milliseconds: 2500));
    await tester.pump(const Duration(milliseconds: 300));
    expect(_inOpening(find.text('Front squat')), findsOneWidget);
    expect(_inOpening(find.text('+9% in 6 weeks')), findsOneWidget);

    await tester.pumpAndSettle();
    expect(find.byType(FinishOpening), findsNothing);
    expect(find.byType(JumpWords), findsNothing);
  });
}
