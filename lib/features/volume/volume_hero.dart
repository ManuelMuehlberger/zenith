import 'package:material_ui/material_ui.dart';

import '../../domain/calendar.dart';
import '../../domain/insights.dart';
import '../../domain/profile.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/charts.dart';
import '../../ui/controls.dart';
import '../../ui/surfaces.dart';
import 'volume_controller.dart';
import 'volume_texts.dart';

/// The amount, its unit, one bar for each week and how it compares.
class VolumeHero extends StatelessWidget {
  const VolumeHero({
    required this.report,
    required this.frame,
    required this.weightUnit,
    required this.today,
    required this.controller,
    this.first = 0,
    super.key,
  });

  /// In the unit of the controller.
  final VolumeReport report;
  final Timeframe frame;
  final WeightUnit weightUnit;
  final DateTime today;
  final VolumeController controller;

  /// The oldest block of the report that gets a bar.
  final int first;

  /// The segments reach this far into the padding of the card.
  static const double _inset = 6;

  VolumeTexts get _texts =>
      VolumeTexts(unit: report.unit, weightUnit: weightUnit);

  /// The chosen block. After a change of the history there can be fewer.
  int? get _block => switch (controller.block) {
    final block? when block < report.blocks.length => block,
    _ => null,
  };

  String? get _week => switch (_block) {
    final block? => weekText(report.blocks[block], today, report.period),
    null => null,
  };

  @override
  Widget build(BuildContext context) => ZCard(
    surface: ZSurface.peach,
    padding: const EdgeInsets.fromLTRB(
      ZSize.cardPadding,
      12,
      ZSize.cardPadding - _inset,
      16,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _top(context),
        Padding(
          padding: const EdgeInsets.only(right: _inset),
          child: _rest(context),
        ),
      ],
    ),
  );

  Widget _top(BuildContext context) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: 8,
    runSpacing: 4,
    children: [
      Text(
        _texts.number(report.total.value),
        style: ZText.number.copyWith(
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
        textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
      ),
      // The segments would otherwise take the whole line. They are only as
      // wide as their labels, so that they end at the card's inner edge.
      FittedBox(
        fit: BoxFit.scaleDown,
        child: ZSegments<VolumeUnit>(
          choices: [
            const ZChoice(VolumeUnit.reps, 'Reps'),
            ZChoice(VolumeUnit.kg, weightUnit.name),
          ],
          selected: report.unit,
          onChanged: controller.chooseUnit,
          onColor: true,
          hug: true,
          labelPadding: 19,
        ),
      ),
    ],
  );

  Widget _rest(BuildContext context) {
    // Without a single set there is no chart to show (GR6).
    final trained = report.blocks.any((block) => block.value > 0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 2),
        Text(
          _texts.caption(
            report.total.value,
            frame: frame,
            muscle: report.muscle,
            part: report.part,
            week: _week,
            since: report.blocks.firstOrNull?.from,
          ),
          style: ZText.small,
        ),
        if (trained) ...[const SizedBox(height: 18), _bars()],
        const SizedBox(height: 12),
        _footer(context),
      ],
    );
  }

  Widget _bars() {
    final blocks = report.blocks.sublist(first);
    // Over six months and longer only the running block is orange, as on the
    // overview.
    final long = daysBack(frame) >= daysBack(Timeframe.months6);
    final selected = _block;
    return ZBars(
      values: [for (final block in blocks) block.value],
      selected: selected == null || selected < first ? null : selected - first,
      highlighted: {
        for (final (index, block) in blocks.indexed)
          if (long ? index == blocks.length - 1 : block.inFrame) index,
      },
      usual: report.total.usual,
      onSelected: (index) =>
          controller.chooseBlock(index == null ? null : index + first),
      describe: (index) {
        final block = blocks[index];
        final each = report.period == null ? '' : ' a week';
        return '${weekText(block, today, report.period)}, '
            '${_texts.amount(block.value)}$each';
      },
      bleed: ZSize.cardPadding,
    );
  }

  Widget _footer(BuildContext context) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: 12,
    runSpacing: 4,
    children: [
      Text(
        _texts.verdict(report, frame: frame, oneWeek: controller.block != null),
        style: ZText.smallStrong,
      ),
      if (report.total.usual case final usual?)
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            Container(
              width: 16,
              height: 12,
              decoration: BoxDecoration(
                color: context.z.usualSwatch,
                borderRadius: const BorderRadius.all(Radius.circular(3)),
              ),
            ),
            Flexible(child: Text(_texts.usual(usual), style: ZText.small)),
          ],
        ),
    ],
  );
}
