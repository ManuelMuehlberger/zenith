import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/ui/charts/scrub.dart';

import '../../helpers/redesign_checks.dart';

/// Ten values in 200, each 20 wide.
class _Chart extends StatefulWidget {
  const _Chart(this.picked);
  final List<int?> picked;

  @override
  State<_Chart> createState() => _ChartState();
}

class _ChartState extends State<_Chart> {
  int? _selected;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 200,
    child: ChartScrub(
      count: 10,
      selected: _selected,
      onSelected: (index) {
        widget.picked.add(index);
        setState(() => _selected = index);
      },
      indexAt: (dx, width) => (dx / width * 10).floor().clamp(0, 9),
      describe: (index) => 'value $index',
      focusColor: const ColorScheme.light().primary,
      child: const SizedBox(height: 100, width: 200),
    ),
  );
}

List<String> _haptics(WidgetTester tester) {
  final felt = <String>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'HapticFeedback.vibrate') {
        felt.add('${call.arguments}');
      }
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );
  return felt;
}

void main() {
  testWidgets('dragging picks each value once, with a light tick', (
    tester,
  ) async {
    final felt = _haptics(tester);
    final picked = <int?>[];
    await pumpZ(tester, _Chart(picked));
    final left = tester.getTopLeft(find.byType(ChartScrub));

    final drag = await tester.startGesture(left + const Offset(10, 50));
    for (var x = 40.0; x <= 110; x += 5) {
      await drag.moveTo(left + Offset(x, 50));
      await tester.pump();
    }
    await drag.up();

    expect(picked, [2, 3, 4, 5]);
    expect(felt, List.filled(4, 'HapticFeedbackType.lightImpact'));
  });

  testWidgets('a tap picks and a second tap takes it away', (tester) async {
    final picked = <int?>[];
    await pumpZ(tester, _Chart(picked));
    final at =
        tester.getTopLeft(find.byType(ChartScrub)) + const Offset(50, 50);

    await tester.tapAt(at);
    await tester.pump();
    await tester.tapAt(at);

    expect(picked, [2, null]);
  });

  testWidgets('arrow keys step and escape clears', (tester) async {
    final picked = <int?>[];
    await pumpZ(tester, _Chart(picked));

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);

    expect(picked, [8, 9, null]);
  });

  testWidgets('a screen reader steps through the values', (tester) async {
    final semantics = tester.ensureSemantics();
    final picked = <int?>[];
    await pumpZ(tester, _Chart(picked));
    final node = tester.getSemantics(find.byType(ChartScrub));

    expect(node.value, 'value 9');
    expect(node.decreasedValue, 'value 8');
    tester.binding.performSemanticsAction(
      SemanticsActionEvent(
        type: SemanticsAction.decrease,
        viewId: tester.view.viewId,
        nodeId: node.id,
      ),
    );

    expect(picked, [8]);
    semantics.dispose();
  });

  testWidgets('a drag up or down scrolls the page', (tester) async {
    final picked = <int?>[];
    final page = ScrollController();
    addTearDown(page.dispose);
    await pumpZ(
      tester,
      ListView(
        controller: page,
        children: [_Chart(picked), const SizedBox(height: 2000)],
      ),
    );

    await tester.drag(find.byType(ChartScrub), const Offset(0, -80));
    await tester.pumpAndSettle();

    expect(page.offset, greaterThan(0));
    expect(picked, isEmpty);
  });

  testWidgets('without a way to pick, all values are read out', (tester) async {
    await pumpZ(
      tester,
      ChartScrub(
        count: 2,
        selected: null,
        onSelected: null,
        indexAt: (dx, width) => 0,
        describe: (index) => 'value $index',
        focusColor: const ColorScheme.light().primary,
        child: const SizedBox(height: 10, width: 10),
      ),
    );

    expect(find.bySemanticsLabel('value 0, value 1'), findsOneWidget);
  });
}
