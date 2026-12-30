import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/features/running/page_tint.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/theme/zenith_tokens.dart';

import '../../helpers/redesign_checks.dart';

void main() {
  testWidgets('the ground goes from the tint to the page', (tester) async {
    await pumpZ(tester, const SizedBox(key: Key('here')));
    final context = tester.element(find.byKey(const Key('here')));
    final tint = RunningTones.light.coverTints[CoverColor.steel.index];
    Color at(double y) => pageGround(context, CoverColor.steel, y);

    expect(at(0), tint);
    expect(at(165), Color.lerp(tint, ZColors.light.page, 0.5));
    expect(at(330), ZColors.light.page);
    expect(at(900), ZColors.light.page);
  });

  testWidgets('it takes no touches', (tester) async {
    var taps = 0;
    await pumpZ(
      tester,
      Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => taps++,
            ),
          ),
          const PageTint(color: CoverColor.orange),
        ],
      ),
    );

    await tester.tapAt(const Offset(100, 100));

    expect(taps, 1);
  });
}
