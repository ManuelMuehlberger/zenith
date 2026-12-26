import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../domain/periods.dart';
import '../../domain/wording.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/surfaces.dart';
import 'insight_card.dart';
import 'insights_data.dart';

/// "All": the sets a week of each month, quarter or year.
class VolumeAllTile extends StatelessWidget {
  const VolumeAllTile({required this.data, required this.onTap, super.key});
  final InsightsData data;
  final VoidCallback onTap;

  static const _height = 76.0;

  @override
  Widget build(BuildContext context) {
    final blocks = data.volume.blocks;
    final unit = data.volume.period ?? PeriodUnit.month;
    return InsightTile(
      title: 'Volume',
      surface: ZSurface.peach,
      onTap: onTap,
      graph: blocks.every((block) => block.value <= 0)
          ? null
          : Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: ZSize.tilePadding,
              ),
              child: ExcludeSemantics(
                child: RepaintBoundary(
                  child: CustomPaint(
                    size: const Size(double.infinity, _height),
                    painter: PeriodBarsPainter(
                      [for (final block in blocks) block.value],
                      now: context.z.accent,
                      before: context.art.chart.barOnPeach,
                    ),
                  ),
                ),
              ),
            ),
      value: countText(data.volume.total.value, 'set'),
      note: 'a week, by ${unit.name}',
    );
  }
}

/// Thin bars from edge to edge, the running period orange.
// policy: allow-public-api its tests read the bars.
class PeriodBarsPainter extends CustomPainter {
  PeriodBarsPainter(this.values, {required this.now, required this.before});
  final List<double> values;

  /// The running period, and all before it.
  final Color now, before;

  static const _widest = 12.0;
  static const _lowest = 3.0;

  List<Rect> bars(Size size) {
    final count = values.length;
    final gap = count > 24 ? 2.0 : 3.0;
    final width = max(
      0.5,
      min(_widest, (size.width - gap * (count - 1)) / count),
    );
    // Few bars are spread over the width, as many fill it.
    final step = count < 2 ? 0.0 : (size.width - width) / (count - 1);
    final top = values.fold(0.0, max);
    return [
      for (final (index, value) in values.indexed)
        Rect.fromLTRB(
          index * step,
          size.height -
              (top <= 0 || value <= 0
                  ? _lowest
                  : max(_lowest, size.height * value / top)),
          index * step + width,
          size.height,
        ),
    ];
  }

  @override
  void paint(Canvas canvas, Size size) {
    for (final (index, bar) in bars(size).indexed) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(bar, Radius.circular(min(3, bar.width / 2))),
        Paint()..color = index == values.length - 1 ? now : before,
      );
    }
  }

  @override
  bool shouldRepaint(PeriodBarsPainter old) =>
      values != old.values || now != old.now || before != old.before;
}
