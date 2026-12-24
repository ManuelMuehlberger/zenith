import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/features/insights/all_tiles.dart';
import 'package:zenith/theme/zenith_tokens.dart';

import 'insights_harness.dart';

const _now = Color(0xFFFF5330);

void main() {
  testWidgets('shows a bar for each month and the sets a week', (tester) async {
    final data = read(Timeframe.all);
    await pumpCard(tester, VolumeAllTile(data: data, onTap: () {}));

    expect(find.text('a week, by month'), findsOneWidget);
    final paint = tester.widget<CustomPaint>(
      find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is PeriodBarsPainter,
      ),
    );
    final painter = paint.painter! as PeriodBarsPainter;
    expect(painter.values, hasLength(data.volume.blocks.length));
    expect(painter.now, ZColors.light.accent);
  });

  testWidgets('has no bars without a set', (tester) async {
    await pumpCard(
      tester,
      VolumeAllTile(
        data: read(Timeframe.all, sampleStores(SampleVariant.empty)),
        onTap: () {},
      ),
    );

    expect(find.text('0 sets'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is PeriodBarsPainter,
      ),
      findsNothing,
    );
  });

  test('spreads few bars and fits 120 into a tile', () {
    const size = Size(146, 76);
    final three = PeriodBarsPainter([10, 0, 20], _now).bars(size);
    expect([for (final b in three) b.width], everyElement(12));
    expect((three.first.left, three.last.right), (0, 146));
    expect([for (final b in three) b.height], [38, 3, 76]);

    final many = PeriodBarsPainter(List.filled(120, 5), _now).bars(size);
    expect(many.last.right, lessThanOrEqualTo(146.01));
    expect(many.first.width, greaterThanOrEqualTo(0.5));

    expect(PeriodBarsPainter([4], _now).bars(size).single.left, 0);
  });
}
