import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/ui/surfaces.dart';

import '../helpers/redesign_checks.dart';

/// A button that runs [action] with a context inside the app.
Widget _trigger(void Function(BuildContext) action) => Builder(
  builder: (context) =>
      TextButton(onPressed: () => action(context), child: const Text('go')),
);

void main() {
  testWidgets('a page shows header, children and bottom', (tester) async {
    var taps = 0;
    await pumpZ(
      tester,
      ZPage(
        header: const ZHeader(title: 'Title'),
        bottom: const Text('bottom'),
        children: [
          ZCard(onTap: () => taps++, child: const Text('card')),
          ZRow(title: 'row', value: '1', arrow: true, onTap: () => taps++),
          const ZSectionTitle('section', note: 'note'),
          const ZChangePill('Same'),
          ZProblemCard(text: 'problem', onRetry: () => taps++),
        ],
      ),
    );

    for (final text in ['Title', 'section', 'Same', 'problem', 'bottom']) {
      expect(find.text(text), findsOneWidget);
    }
    await tester.tap(find.text('card'));
    await tester.tap(find.text('row'));
    await tester.tap(find.text('Try again'));
    expect(taps, 3);
    expect(tester.getTopLeft(find.byType(ZCard).first).dx, 12);
  });

  test('every cover colour has its surface', () {
    expect(CoverColor.values.map(surfaceOf).map((s) => s.name), [
      'orange',
      'peach',
      'steel',
      'night',
      'white',
    ]);
  });

  testWidgets('a sheet opens and closes with a tap outside', (tester) async {
    await pumpZ(
      tester,
      _trigger(
        (context) => unawaited(
          showZSheet<void>(
            context,
            title: 'Rest',
            builder: (_) => const Text('content'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(find.text('Rest'), findsOneWidget);
    expect(find.text('content'), findsOneWidget);

    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.text('content'), findsNothing);
  });

  testWidgets('a new note replaces the old one and leaves', (tester) async {
    var undone = 0;
    var count = 0;
    await pumpZ(
      tester,
      _trigger(
        (context) =>
            showZNote(context, 'note ${++count}', onUndo: () => undone++),
      ),
    );

    await tester.tap(find.text('go'));
    await tester.tap(find.text('go'));
    await tester.pump();
    expect(find.text('note 1'), findsNothing);
    expect(find.text('note 2'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await tester.pump();
    expect(undone, 1);
    expect(find.text('note 2'), findsNothing);

    await tester.tap(find.text('go'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 4));
    expect(find.text('note 3'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('note 3'), findsNothing);
  });
}
