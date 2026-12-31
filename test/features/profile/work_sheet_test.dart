import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/profile/work_sheet.dart';
import 'package:zenith/ui/controls.dart';

import '../../helpers/redesign_checks.dart';

void main() {
  late Completer<int?> work;
  late List<int?> answers;
  var runs = 0;
  setUp(() {
    answers = [];
    runs = 0;
  });

  Future<void> open(
    WidgetTester tester, {
    bool starts = false,
    bool isReady = true,
  }) async {
    work = Completer();
    await pumpZ(
      tester,
      Builder(
        builder: (context) => ZButton(
          'Open',
          onPressed: () async => answers.add(
            await showWorkSheet<int>(
              context,
              title: 'Work',
              builder: (_) => const WorkProblem('Look out'),
              choices: () => [
                WorkChoice(
                  'Do it',
                  isReady
                      ? () {
                          runs++;
                          return work.future;
                        }
                      : null,
                ),
                const WorkChoice.close('Seven', answer: 7),
                const WorkChoice.close('Cancel'),
              ],
              starts: starts,
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
  }

  bool canTap(WidgetTester tester, String label) =>
      tester.widget<ZButton>(find.widgetWithText(ZButton, label)).onPressed !=
      null;

  testWidgets('stays open and busy until the work is done', (tester) async {
    final semantics = tester.ensureSemantics();
    await open(tester);
    expect(
      tester.getSemantics(find.text('Look out')),
      isSemantics(isLiveRegion: true),
    );
    await tester.tap(find.text('Do it'));
    await tester.pumpAndSettle();
    expect(canTap(tester, 'One moment'), isFalse);
    expect(canTap(tester, 'Cancel'), isFalse);
    expect(answers, isEmpty);

    // Without an answer it can be tried again.
    work.complete(null);
    await tester.pumpAndSettle();
    expect(canTap(tester, 'Do it'), isTrue);
    work = Completer();
    await tester.tap(find.text('Do it'));
    work.complete(3);
    await tester.pumpAndSettle();
    expect(answers, [3]);
    expect(runs, 2);
    semantics.dispose();
  });

  testWidgets('a closed sheet still gives the answer', (tester) async {
    await open(tester);
    await tester.tap(find.text('Do it'));
    await tester.pump();
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(find.text('Work'), findsNothing);
    expect(answers, isEmpty);
    work.complete(3);
    await tester.pumpAndSettle();
    expect(answers, [3]);
  });

  testWidgets('can begin by itself, and can be left at once', (tester) async {
    await open(tester, starts: true);
    expect(runs, 1);
    work.complete(4);
    await tester.pumpAndSettle();
    expect(answers, [4]);

    await open(tester);
    await tester.tap(find.text('Seven'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(answers, [4, 7, null]);
    expect(runs, 1);
  });

  testWidgets('a button that misses something cannot be used', (tester) async {
    await open(tester, isReady: false);
    expect(canTap(tester, 'Do it'), isFalse);
    expect(canTap(tester, 'Cancel'), isTrue);
  });
}
