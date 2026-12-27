import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/workouts/workouts_selection.dart';

void main() {
  test('the first card is open until the user chooses', () {
    final selection = WorkoutsSelection()..first = 'a';
    addTearDown(selection.dispose);

    expect(selection.openPlan, 'a');
    selection.togglePlan('b');
    expect(selection.openPlan, 'b');
    selection.togglePlan('b');
    expect(selection.openPlan, isNull);
  });

  test('a folder that opens or closes closes the card', () {
    final selection = WorkoutsSelection()..first = 'a';
    addTearDown(selection.dispose);

    selection.toggleFolder('travel');
    expect(selection.openFolder, 'travel');
    expect(selection.openPlan, isNull);

    selection.togglePlan('c');
    selection.toggleFolder('travel');
    expect(selection.openFolder, isNull);
    expect(selection.openPlan, isNull);

    selection.showFolder('short');
    selection.showFolder('short');
    expect(selection.openFolder, 'short');
  });

  testWidgets('builds again only when its own value changes', (tester) async {
    final first = WorkoutsSelection();
    final second = WorkoutsSelection()..first = 'a';
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    var builds = 0;
    Widget builder(WorkoutsSelection selection) => SelectionBuilder<bool>(
      selection: selection,
      select: () => selection.openPlan == 'a',
      builder: (_, open) {
        builds++;
        return Text('$open', textDirection: TextDirection.ltr);
      },
    );

    await tester.pumpWidget(builder(first));
    first.togglePlan('b');
    await tester.pump();
    expect(builds, 1);
    first.togglePlan('a');
    await tester.pump();
    expect(find.text('true'), findsOneWidget);
    expect(builds, 2);

    await tester.pumpWidget(builder(second));
    expect(find.text('true'), findsOneWidget);
    second.togglePlan('a');
    await tester.pump();
    expect(find.text('false'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    second.togglePlan('a');
  });

  test('the open card stays open when another one becomes the first', () {
    final selection = WorkoutsSelection()..first = 'a';
    selection.settle();
    selection.first = 'b';
    expect(selection.openPlan, 'a');
    selection.settle(closing: 'a');
    expect(selection.openPlan, isNull);
  });

  test('another folder opens without closing the card', () {
    final selection = WorkoutsSelection()
      ..toggleFolder('f')
      ..togglePlan('a');
    var changes = 0;
    selection.addListener(() => changes++);
    selection.swapFolder('g');
    expect((selection.openFolder, selection.openPlan), ('g', 'a'));
    selection.swapFolder('g');
    expect(changes, 1);
  });
}
