import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/workouts/pile.dart';
import 'package:zenith/theme/zenith_theme.dart';

/// Five piled cards of 104 that overlap by 28, then something else, on a page
/// of 400.
Widget _page({
  ScrollController? controller,
  ValueChanged<int>? onTap,
  bool calm = false,
  double first = 104,
}) => MaterialApp(
  theme: zenithTheme(),
  home: Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: calm),
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: 300,
          height: 400,
          child: SingleChildScrollView(
            controller: controller,
            child: PileColumn(
              piled: 5,
              leads: const [0, -28, -28, -28, -28, 14],
              children: [
                for (var i = 0; i < 5; i++)
                  GestureDetector(
                    key: ValueKey(i),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onTap?.call(i),
                    child: SizedBox(
                      height: i == 0 ? first : 104,
                      child: Center(
                        child: Builder(
                          builder: (context) => TextButton(
                            onPressed: () => PileColumn.reveal(context),
                            child: Text('reveal $i'),
                          ),
                        ),
                      ),
                    ),
                  ),
                const SizedBox(
                  key: Key('after'),
                  height: 700,
                  child: ColoredBox(color: Colors.white),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  ),
);

Rect _card(WidgetTester tester, int i) =>
    tester.getRect(find.byKey(ValueKey(i)));

void main() {
  testWidgets('lays the children out with their leads', (tester) async {
    await tester.pumpWidget(_page());

    expect(
      [for (var i = 0; i < 5; i++) _card(tester, i).top],
      [0, 76, 152, 228, 304],
    );
    expect(tester.getTopLeft(find.byKey(const Key('after'))).dy, 422);
  });

  testWidgets('cards stay near the top and shrink under the next', (
    tester,
  ) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_page(controller: controller));

    controller.jumpTo(100);
    await tester.pump();

    // The first two are held, 7 apart. The third is not there yet.
    expect(_card(tester, 0).top, 0);
    expect(_card(tester, 1).top, 7);
    expect(_card(tester, 2).top, 52);
    // The first is nearly covered and so nearly as small as it gets.
    expect(_card(tester, 0).width, closeTo(300 * (1 - .06 * 69 / 76), .1));
    expect(_card(tester, 2).width, 300);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a covered card takes taps only where it shows', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    final tapped = <int>[];
    await tester.pumpWidget(_page(controller: controller, onTap: tapped.add));
    controller.jumpTo(100);
    await tester.pump();

    await tester.tapAt(const Offset(30, 4));
    await tester.tapAt(const Offset(30, 40));
    expect(tapped, [0, 1]);
  });

  testWidgets('what follows covers the last card', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    final tapped = <int>[];
    await tester.pumpWidget(_page(controller: controller, onTap: tapped.add));

    // The last card is held at 28 and partly under what follows.
    controller.jumpTo(340);
    await tester.pump();
    expect(_card(tester, 4).top, 28);
    await tester.tapAt(const Offset(30, 40));
    expect(tapped, [4]);

    // Now nothing of it is left.
    controller.jumpTo(500);
    await tester.pump();
    await tester.tapAt(const Offset(30, 40));
    expect(tapped, [4]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a card higher than the page is held by its end', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_page(controller: controller, first: 600));

    controller.jumpTo(100);
    await tester.pump();
    expect(_card(tester, 0).top, -100);

    controller.jumpTo(300);
    await tester.pump();
    expect(_card(tester, 0).bottom, closeTo(400 - 12, 40));
  });

  testWidgets('a kept card is not held where its end would stay hidden', (
    tester,
  ) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    Widget page({required bool whole, required double after}) => MaterialApp(
      home: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: 300,
          height: 400,
          child: SingleChildScrollView(
            controller: controller,
            child: PileColumn(
              piled: 1,
              leads: const [0, 0],
              children: [
                PileKeepEnd(
                  whole: whole,
                  child: const SizedBox(key: ValueKey(0), height: 600),
                ),
                SizedBox(height: after),
              ],
            ),
          ),
        ),
      ),
    );

    await tester.pumpWidget(page(whole: false, after: 100));
    controller.jumpTo(300);
    await tester.pump();
    expect(_card(tester, 0).top, -212);

    await tester.pumpWidget(page(whole: true, after: 100));
    await tester.pump();
    expect(_card(tester, 0).top, -300);

    // With its end above the view at the end of the scroll, it is held.
    await tester.pumpWidget(page(whole: true, after: 700));
    await tester.pump();
    expect(_card(tester, 0).top, -212);
  });

  testWidgets('reveal scrolls back to a held card', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_page(controller: controller));
    controller.jumpTo(200);
    await tester.pump();

    tester
        .widget<TextButton>(find.widgetWithText(TextButton, 'reveal 1'))
        .onPressed!();
    await tester.pumpAndSettle();

    // Its own place is 76, and it is held 7 down.
    expect(controller.offset, 69);

    tester
        .widget<TextButton>(find.widgetWithText(TextButton, 'reveal 4'))
        .onPressed!();
    await tester.pumpAndSettle();
    expect(controller.offset, 69);
  });

  testWidgets('the pile ends when less motion is asked for', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_page(controller: controller));
    controller.jumpTo(100);
    await tester.pump();
    expect(_card(tester, 0).top, 0);

    await tester.pumpWidget(_page(controller: controller, calm: true));
    await tester.pumpAndSettle();
    expect(_card(tester, 0).top, -100);
  });

  testWidgets('with reduced motion it scrolls like any column', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_page(controller: controller, calm: true));

    controller.jumpTo(100);
    await tester.pump();

    expect(_card(tester, 0).top, -100);
    expect(_card(tester, 0).width, 300);
    expect(_card(tester, 1).top, -24);
  });

  Widget column(int turn, {int? hidden, PileSlot? slot, bool calm = false}) =>
      MaterialApp(
        theme: zenithTheme(),
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: calm),
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 300,
              child: PileColumn(
                turn: turn,
                hidden: hidden,
                slot: slot,
                leads: const [-28, -28, 14],
                children: [
                  for (var i = 0; i < 3; i++)
                    SizedBox(key: ValueKey(i), height: 104),
                ],
              ),
            ),
          ),
        ),
      );
  double top(WidgetTester tester, int i) =>
      tester.getTopLeft(find.byKey(ValueKey(i))).dy;

  testWidgets('a slot holds room open and a hidden child takes none', (
    tester,
  ) async {
    await tester.pumpWidget(column(0));
    expect([top(tester, 0), top(tester, 1), top(tester, 2)], [0, 76, 194]);

    // The room of the first one is where that was.
    const first = (index: 0, lead: -28.0, height: 104.0);
    await tester.pumpWidget(column(0, hidden: 0, slot: first));
    expect([top(tester, 1), top(tester, 2)], [76, 194]);
    final pile = tester.renderObject(find.byType(PileColumn)) as RenderPile;
    expect(pile.slotTop, 0);
    expect(pile.spotOf(1), (top: 76, height: 104));

    const second = (index: 2, lead: -28.0, height: 104.0);
    await tester.pumpWidget(column(0, hidden: 0, slot: second));
    expect([top(tester, 1), top(tester, 2)], [0, 194]);
    expect(pile.slotTop, 76);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('with another turn the children slide', (tester) async {
    await tester.pumpWidget(column(0));
    const slot = (index: 0, lead: 0.0, height: 100.0);
    await tester.pumpWidget(column(1, slot: slot));
    expect(top(tester, 0), 0);
    await tester.pump(const Duration(milliseconds: 60));
    final way = top(tester, 0);
    expect(way, inExclusiveRange(0, 72));

    // Another turn goes on from where they are.
    await tester.pumpWidget(column(2));
    expect(top(tester, 0), closeTo(way, 0.1));
    await tester.pumpAndSettle();
    expect(top(tester, 0), 0);

    await tester.pumpWidget(column(3, slot: slot, calm: true));
    expect(top(tester, 0), 72);
  });
}
