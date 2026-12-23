import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/finish/first_medal.dart';
import 'package:zenith/theme/zenith_tokens.dart';

import '../../helpers/redesign_checks.dart';

void main() {
  testWidgets('is ink with a 1 in the middle', (tester) async {
    await pumpZ(tester, const FirstMedal(size: 104), textScale: 2);

    expect(tester.getSize(find.byType(FirstMedal)), const Size(104, 104));
    expect(
      tester.getCenter(find.text('1')),
      tester.getCenter(find.byType(FirstMedal)),
    );
    expect(
      find.descendant(
        of: find.byType(FirstMedal),
        matching: find.byType(CustomPaint),
      ),
      paints..circle(color: ZColors.light.ink),
    );
  });
}
