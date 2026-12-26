import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/icons.dart';
import 'package:zenith/ui/surfaces.dart';

import '../../helpers/contrast.dart';
import '../../helpers/redesign_checks.dart';

var _count = 0;
var _undone = 0;

/// A button that shows the next note.
Widget _trigger({bool undo = true}) => Builder(
  builder: (context) => TextButton(
    onPressed: () => showZNote(
      context,
      'note ${++_count}',
      onUndo: undo ? () => _undone++ : null,
      icon: undo ? null : ZIcon.check,
    ),
    child: const Text('go'),
  ),
);

/// The note's black pill.
Rect _pill(WidgetTester tester, String text) => tester.getRect(
  find.ancestor(of: find.text(text), matching: find.byType(Container)).first,
);

Future<void> _show(WidgetTester tester) async {
  await tester.tap(find.text('go'));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    _count = 0;
    _undone = 0;
  });

  testWidgets('shows a note on an overlay without a context in it', (
    tester,
  ) async {
    await pumpZ(tester, const SizedBox(key: Key('page')));
    final overlay = Navigator.of(
      tester.element(find.byKey(const Key('page'))),
    ).overlay!;

    showZNoteOn(overlay, 'from outside', onUndo: () => _undone++);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();

    expect(_undone, 1);
    expect(find.text('from outside'), findsNothing);
  });

  testWidgets('a new note replaces the old one', (tester) async {
    await pumpZ(tester, _trigger());

    await _show(tester);
    await _show(tester);
    expect(find.text('note 1'), findsNothing);

    await tester.tap(find.text('Undo'));
    await tester.pump();
    expect(_undone, 1);
    expect(find.text('note 2'), findsNothing);
  });

  for (final (undo, milliseconds) in [(true, 5000), (false, 3500)]) {
    testWidgets('a note stays $milliseconds ms', (tester) async {
      await pumpZ(tester, _trigger(undo: undo));
      await tester.tap(find.text('go'));
      await tester.pump();

      await tester.pump(Duration(milliseconds: milliseconds - 100));
      expect(find.text('note 1'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('note 1'), findsNothing);
    });
  }

  testWidgets('it floats 24 above the edge without a bar', (tester) async {
    await pumpZ(tester, _trigger(undo: false));
    await _show(tester);

    expect(_pill(tester, 'note 1'), const Rect.fromLTRB(12, 764, 378, 820));
  });

  testWidgets('it stays above a bar and Undo works after the page was left', (
    tester,
  ) async {
    final navigator = GlobalKey<NavigatorState>();
    await pumpZ(
      tester,
      Navigator(
        key: navigator,
        onGenerateRoute: (_) => MaterialPageRoute<void>(
          builder: (_) => const Scaffold(
            body: Column(
              children: [
                Spacer(),
                ZNoteFloor(child: SizedBox(height: 80, width: 390)),
              ],
            ),
          ),
        ),
      ),
    );
    unawaited(
      navigator.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => ZPage(
            header: const ZHeader(title: 'Workout'),
            bottom: const SizedBox(height: 56),
            children: [_trigger()],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await _show(tester);
    // The bottom button's bar is 1 + 10 + 56 + 18 high.
    expect(_pill(tester, 'note 1').bottom, 844 - 85 - 16);

    navigator.currentState!.pop();
    await tester.pumpAndSettle();
    expect(_pill(tester, 'note 1').bottom, 844 - 80 - 16);

    await tester.tap(find.text('Undo'));
    await tester.pump();
    expect(_undone, 1);
  });

  testWidgets('its targets are named and large text fits', (tester) async {
    await pumpZ(tester, _trigger(), size: const Size(360, 780), textScale: 2);
    await _show(tester);

    expect(tester.takeException(), isNull);
    await expectAccessibleTargets(tester);
  });

  testWidgets('it is announced and still with reduced motion', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpZ(tester, _trigger(), calm: true);

    await tester.tap(find.text('go'));
    await tester.pump();
    await tester.pump();

    expect(
      tester.getSemantics(find.text('note 1')),
      matchesSemantics(label: 'note 1', isLiveRegion: true),
    );
    expect(_pill(tester, 'note 1').bottom, 820);
    expect(tester.hasRunningAnimations, isFalse);
    semantics.dispose();
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('it is seen on a dark page, with white text', (tester) async {
    await pumpZ(tester, _trigger(), dark: true);
    await _show(tester);

    final text = find.text('note $_count');
    final box = tester.widget<Container>(
      find.ancestor(of: text, matching: find.byType(Container)).first,
    );
    final ground = (box.decoration! as BoxDecoration).color!;
    final colour = tester
        .renderObject<RenderParagraph>(text)
        .text
        .style!
        .color!;
    expect(contrastOf(colour, ground), greaterThan(7));
    expect(contrastOf(ground, ZColors.dark.page), greaterThan(1.5));
    await tester.pump(const Duration(seconds: 6));
  });
}
