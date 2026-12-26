import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/controls.dart';

import '../../helpers/redesign_checks.dart';

const _z = ZColors.light;

/// The colour of the box that [finder] stands in.
Color? _fill(WidgetTester tester, Finder finder) {
  final box = tester.widget<Container>(
    find.ancestor(of: finder, matching: find.byType(Container)).first,
  );
  return switch (box.decoration) {
    BoxDecoration(:final color) => color,
    ShapeDecoration(:final color) => color,
    _ => null,
  };
}

void main() {
  testWidgets('buttons have their final heights and colours', (tester) async {
    await pumpZ(
      tester,
      Column(
        children: [
          const ZButton('Give it a name', onPressed: null),
          ZButton('Add exercises', kind: ZButtonKind.dashed, onPressed: () {}),
          ZSmallButton('Finish', onPressed: () {}),
        ],
      ),
    );

    expect(tester.getSize(find.byType(ZButton).first), const Size(390, 56));
    expect(tester.getSize(find.byType(ZButton).last), const Size(390, 60));
    expect(tester.getSize(find.byType(ZSmallButton)).height, 44);
    expect(_fill(tester, find.text('Give it a name')), _z.line);
    expect(
      tester.widget<Text>(find.text('Give it a name')).style!.color,
      _z.inkSoft,
    );
  });

  testWidgets('a main button on dark is white, on a dark card black', (
    tester,
  ) async {
    await pumpZ(
      tester,
      Column(
        children: [
          ZButton('Start', onDark: true, onPressed: () {}),
          ZButton('Go', onDark: true, onColor: true, onPressed: () {}),
        ],
      ),
    );

    expect(_fill(tester, find.text('Start')), _z.onNight);
    expect(tester.widget<Text>(find.text('Start')).style!.color, _z.ink);
    expect(_fill(tester, find.text('Go')), _z.ink);
  });

  testWidgets('a second button on dark is grey with white text', (
    tester,
  ) async {
    await pumpZ(
      tester,
      ZButton(
        'Pause',
        kind: ZButtonKind.second,
        onDark: true,
        onPressed: () {},
      ),
    );

    expect(_fill(tester, find.text('Pause')), _z.noteButton);
    expect(tester.widget<Text>(find.text('Pause')).style!.color, _z.onNight);
  });

  testWidgets('a raised small button on dark is white with dark text', (
    tester,
  ) async {
    await pumpZ(
      tester,
      ZSmallButton(
        'Change',
        kind: ZSmallKind.raised,
        onDark: true,
        onPressed: () {},
      ),
    );

    expect(_fill(tester, find.text('Change')), _z.onNight);
    expect(tester.widget<Text>(find.text('Change')).style!.color, _z.ink);
  });
}
