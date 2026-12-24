import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/ui/training.dart';

import '../../helpers/redesign_checks.dart';

void main() {
  testWidgets('the dial is a button only when it can be tapped', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    var taps = 0;
    await pumpZ(
      tester,
      Column(
        children: [
          TickDial(
            share: 0.4,
            value: '4:12',
            caption: 'of 10 min',
            onDark: true,
            onTap: () => taps++,
          ),
          const TickDial(share: 1.2, value: '72', caption: 'min average'),
        ],
      ),
    );

    await tester.tap(find.text('4:12'));

    expect(taps, 1);
    expect(find.bySemanticsLabel('Time 4:12, type it in'), findsOneWidget);
    expect(find.bySemanticsLabel('72\nmin average'), findsOneWidget);
    expect(tester.getSize(find.byType(TickDial).first).height, 236);
    semantics.dispose();
  });

  testWidgets('the time can be opened from the keyboard', (tester) async {
    var taps = 0;
    await pumpZ(
      tester,
      TickDial(
        share: 0.4,
        value: '4:12',
        caption: 'of 10 min',
        onDark: true,
        onTap: () => taps++,
      ),
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);

    expect(taps, 1);
  });
}
