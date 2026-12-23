import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/home/first_disc.dart';

import '../../helpers/redesign_checks.dart';

void main() {
  testWidgets('it keeps its size and number with large text', (tester) async {
    await pumpZ(tester, const FirstDisc(size: 96), textScale: 2);

    expect(tester.getSize(find.byType(FirstDisc)), const Size.square(96));
    expect(tester.getSize(find.text('1')).height, lessThan(48));
  });
}
