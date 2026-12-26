import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../domain/insights.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/charts.dart';
import '../../ui/surfaces.dart';
import 'insight_card.dart';
import 'insights_data.dart';
import 'insights_texts.dart';

String _verdict(VolumeAmount total) =>
    verdictText(total.verdict, trained: total.value > 0);

/// 7 days: how much and how that compares.
class VolumeTile extends StatelessWidget {
  const VolumeTile({required this.data, required this.onTap, super.key});
  final InsightsData data;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InsightTile(
    title: 'Volume',
    surface: ZSurface.peach,
    onTap: onTap,
    value: countText(data.volume.total.value, 'set'),
    note: _verdict(data.volume.total),
  );
}

/// 4 weeks: one bar for each week, the average and the muscles that lag.
class VolumeWeeksCard extends StatelessWidget {
  const VolumeWeeksCard({required this.data, required this.onTap, super.key});
  final InsightsData data;
  final VoidCallback onTap;

  static const _side = ZSize.cardPadding;

  List<VolumeBlock> get _blocks {
    final blocks = data.volume.blocks;
    return blocks.sublist(max(0, blocks.length - data.frame.blocks));
  }

  @override
  Widget build(BuildContext context) {
    final total = data.volume.total;
    final less = data.lessTrained;
    return InsightCard(
      surface: ZSurface.peach,
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(_side, 16, _side, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const CardTitle('Volume'),
          const SizedBox(height: cardGap),
          // Never an empty chart (GR6).
          if (_blocks.any((block) => block.value > 0)) ...[
            _bars(),
            const SizedBox(height: cardGap),
          ],
          ValueWithNote(countText(total.value, 'set'), 'a week'),
          const SizedBox(height: 10),
          _comparison(context, total),
          if (less.isNotEmpty) ...[
            const SizedBox(height: 10),
            _less(context, musclesText(less)),
          ],
        ],
      ),
    );
  }

  Widget _bars() {
    final blocks = _blocks;
    String amount(int i) => numberText((blocks[i].value * 2).round() / 2);
    String day(int i) =>
        i == blocks.length - 1 ? 'Today' : dateText(blocks[i].to, data.today);
    return ZBars(
      values: [for (final block in blocks) block.value],
      // Only the running week is orange, as in the design.
      highlighted: {blocks.length - 1},
      usual: data.volume.total.usual,
      height: 128,
      inside: [for (var i = 0; i < blocks.length; i++) amount(i)],
      below: [for (var i = 0; i < blocks.length; i++) day(i)],
      describe: (i) => '${day(i)}, ${countText(blocks[i].value, 'set')}',
      bleed: _side,
    );
  }

  Widget _comparison(BuildContext context, VolumeAmount total) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: 12,
    runSpacing: 4,
    children: [
      Text(_verdict(total), style: ZText.smallStrong),
      if (total.usual case final usual?)
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 7,
          children: [
            Container(
              width: 16,
              height: 12,
              decoration: BoxDecoration(
                color: context.z.usualSwatch,
                borderRadius: const BorderRadius.all(Radius.circular(3)),
              ),
            ),
            Flexible(child: Text(_usual(usual), style: ZText.small)),
          ],
        ),
    ],
  );

  String _usual(UsualRange range) {
    final low = numberText(range.low);
    final high = numberText(range.high);
    return low == high ? 'usual $high' : 'usual $low to $high';
  }

  Widget _less(BuildContext context, String muscles) => Container(
    padding: const EdgeInsets.only(top: 12),
    decoration: BoxDecoration(
      border: Border(
        top: BorderSide(color: context.z.onPeach.withValues(alpha: 0.16)),
      ),
    ),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      spacing: 12,
      children: [
        const Text('Less than usual', style: ZText.small),
        Text(muscles, style: ZText.smallStrong),
      ],
    ),
  );
}

/// 6 months: every week of them, the average and the busiest.
class VolumeMonthsCard extends StatelessWidget {
  const VolumeMonthsCard({required this.data, required this.onTap, super.key});
  final InsightsData data;
  final VoidCallback onTap;

  /// Less than the padding of the card, so that the outer bars are at the edges
  /// of the text.
  static const _chartSide = 16.0;
  static const _textSide = ZSize.cardPadding - _chartSide;

  Widget _inset(Widget child) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: _textSide),
    child: child,
  );

  @override
  Widget build(BuildContext context) {
    // The same weeks as the Volume page shows.
    final blocks = data.volume.blocks.sublist(data.volume.firstBar);
    final busiest = blocks.fold(0.0, (top, block) => max(top, block.value));
    return InsightCard(
      surface: ZSurface.peach,
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(_chartSide, 16, _chartSide, 18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: cardGap,
        children: [
          const CardTitle('Volume', inset: _textSide),
          if (busiest > 0) _bars(blocks),
          _inset(
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.end,
              spacing: 12,
              children: [
                ValueWithNote(
                  countText(data.volume.total.value, 'set'),
                  'a week',
                ),
                if (busiest > 0)
                  Text(
                    'busiest ${numberText((busiest * 2).round() / 2)}',
                    style: ZText.small,
                  )
                else
                  Text(_verdict(data.volume.total), style: ZText.small),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _bars(List<VolumeBlock> blocks) => ZBars(
    values: [for (final block in blocks) block.value],
    highlighted: {blocks.length - 1},
    height: 96,
    describe: (i) =>
        '${dateText(blocks[i].to, data.today)}, ${countText(blocks[i].value, 'set')}',
  );
}
