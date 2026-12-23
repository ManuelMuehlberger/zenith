import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/features/exercises/info_header.dart';

import '../../helpers/redesign_checks.dart';

void main() {
  testWidgets('has the name and a back button', (tester) async {
    const header = InfoHeader(name: 'Incline dumbbell press on a low bench');
    await pumpZ(tester, header);

    expect(find.text(header.name), findsOneWidget);
    await expectAccessibleTargets(tester);
    await expectFitsLargeText(tester, header);
  });
}
