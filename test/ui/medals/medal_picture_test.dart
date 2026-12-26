import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/ui/medals/medal.dart';
import 'package:zenith/ui/medals/medal_look.dart';
import 'package:zenith/ui/medals/medal_picture.dart';

import '../../helpers/medals.dart';
import '../../helpers/redesign_checks.dart';

void main() {
  forgetMedalsAfterEach();

  testWidgets('has the medal and its shadow below', (tester) async {
    await tester.runAsync(loadZenithFonts);
    await pumpZ(
      tester,
      Image(
        image: MedalPicture(
          MedalLook.newBest('70', count: 13),
          size: 100,
          pixelRatio: 1,
        ),
      ),
    );
    await drawMedals(tester);

    final image = tester.widget<RawImage>(find.byType(RawImage)).image!;
    final data = (await tester.runAsync(image.toByteData))!;
    int alpha(int x, int y) => data.getUint8((y * image.width + x) * 4 + 3);

    expect((image.width, image.height), (148, 148));
    expect(alpha(74, 74), 255);
    // Below the medal there is only the soft shadow.
    expect(alpha(74, 128), inExclusiveRange(0, 80));
    expect(alpha(74, 2), 0);
  });

  testWidgets('each appearance has its own shadow and picture', (tester) async {
    MedalPicture picture(ShadowTones shadows) => MedalPicture(
      MedalLook.weeks(3),
      size: 40,
      pixelRatio: 1,
      shadows: shadows,
    );
    expect(picture(ShadowTones.light), picture(ShadowTones.light));
    expect(picture(ShadowTones.light), isNot(picture(ShadowTones.dark)));

    await pumpZ(tester, Medal(MedalLook.weeks(3), size: 40));
    await pumpZ(tester, Medal(MedalLook.weeks(3), size: 40), dark: true);
    await tester.pumpAndSettle();
    final shown = tester.widget<Image>(find.byType(Image)).image;
    expect((shown as MedalPicture).shadows, ShadowTones.dark);
  });
}
