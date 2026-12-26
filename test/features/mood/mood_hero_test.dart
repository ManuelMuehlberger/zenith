import '../../helpers/dark.dart';
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/card_route.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/mood.dart';
import 'package:zenith/features/mood/mood_art.dart';
import 'package:zenith/features/mood/mood_hero.dart';
import 'package:zenith/features/mood/mood_view.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/icons.dart';

import '../../helpers/mood_history.dart';
import '../../helpers/redesign_checks.dart';

final _all = moodList(longMoods());
final _span = moodSpan(
  Timeframe.all,
  _all,
  first: _all.first.at,
  today: moodToday,
);

Future<MoodView> _pump(WidgetTester tester, {bool calm = false}) async {
  final view = MoodView();
  await pumpZ(
    tester,
    ListenableBuilder(
      listenable: view,
      builder: (context, _) => SingleChildScrollView(
        child: MoodHero(moods: _all, span: _span, view: view),
      ),
    ),
    calm: calm,
  );
  return view;
}

void main() {
  testWidgets('moves the mouths when a mood stands out', (tester) async {
    final view = await _pump(tester);
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Clear'), findsNothing);

    view.toggle(5);
    await tester.pump();
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpAndSettle();

    await tester.tap(find.bySemanticsLabel('Clear'));
    await tester.pumpAndSettle();
    expect(view.picked, isFalse);
  });

  testWidgets('shows the end at once with reduced motion', (tester) async {
    final view = await _pump(tester, calm: true);
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);

    view.toggle(5);
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('does not fly in again after scrolling back', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    final view = MoodView();
    await pumpZ(
      tester,
      ListView(
        controller: scroll,
        children: [
          MoodHero(moods: _all, span: _span, view: view),
          const SizedBox(height: 6000),
        ],
      ),
    );
    await tester.pumpAndSettle();

    scroll.jumpTo(5000);
    await tester.pumpAndSettle();
    scroll.jumpTo(0);
    await tester.pump();

    expect(find.byType(MoodHero), findsOneWidget);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('arrives with its card instead of flying in', (tester) async {
    final view = MoodView();
    await pumpZ(tester, const SizedBox());
    unawaited(
      tester
          .state<NavigatorState>(find.byType(Navigator).last)
          .push(
            CardRoute<void>(
              builder: (_) => SingleChildScrollView(
                child: MoodHero(moods: _all, span: _span, view: view),
              ),
            ),
          ),
    );
    await tester.pump();
    await tester.pump(ZMotion.cardOpens + const Duration(milliseconds: 20));

    expect(find.byType(MoodHero), findsOneWidget);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('keeps dark words and a black button on orange in dark', (
    tester,
  ) async {
    final view = MoodView()..toggle(5);
    await pumpZ(
      tester,
      inDark(
        SingleChildScrollView(
          child: MoodHero(moods: _all, span: _span, view: view),
        ),
      ),
      calm: true,
    );
    await tester.pump();

    expectTextsRead(tester, find.byType(MoodHero));
    expectIconsRead(tester, find.byType(MoodHero));
    final painter = tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((paint) => paint.painter)
        .whereType<MoodArtPainter>()
        .single;
    expect(painter.ink, ZColors.dark.onAccent);
    expect(groundsOf(tester, find.byType(ZGlyph)), [ZColors.dark.onPaper]);
  });
}
