import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/ui/mood_faces.dart';

import '../helpers/redesign_checks.dart';

void main() {
  testWidgets('a tap chooses, one on the chosen face takes it back', (
    tester,
  ) async {
    final chosen = <int?>[];
    final faces = MoodFaces(selected: 4, onChanged: chosen.add);
    await pumpZ(tester, faces);

    await tester.tap(find.bySemanticsLabel('Great'));
    await tester.tap(find.bySemanticsLabel('Good'));

    expect(chosen, [5, null]);
    await expectAccessibleTargets(tester);
    await expectFitsLargeText(tester, faces);
  });
}
