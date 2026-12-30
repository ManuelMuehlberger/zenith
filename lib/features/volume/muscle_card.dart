import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../domain/calendar.dart';
import '../../domain/insights.dart';
import '../../domain/muscle.dart';
import '../../domain/profile.dart';
import '../../domain/wording.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/figure.dart';
import '../../ui/surfaces.dart';
import '../../ui/text_scale.dart';
import '../../ui/unfold.dart';
import 'muscle_row.dart';
import 'muscle_strip.dart';
import 'volume_controller.dart';
import 'volume_help_sheet.dart';

/// The figure beside the eleven muscles. The chosen one of the split muscles
/// opens into its parts.
class MuscleCard extends StatelessWidget {
  const MuscleCard({
    required this.reps,
    required this.shape,
    required this.controller,
    required this.frame,
    this.first = 0,
    this.weightUnit = WeightUnit.kg,
    super.key,
  });

  /// Always in reps, whatever unit the chart shows.
  final VolumeReport reps;
  final FigureShape shape;
  final VolumeController controller;
  final Timeframe frame;

  /// The oldest block of the report that gets a field, like the bars.
  final int first;

  /// Of the chart, which can show weight instead of reps.
  final WeightUnit weightUnit;

  static const double _figureWidth = 171;
  static const double _figureHeight = 372;

  /// The turn button reaches below the feet.
  static const double _below = 30;

  /// Narrower than this, a muscle and its amount no longer fit on one line.
  static const double _rowsWidth = 140;
  static const double _between = 8;

  VolumeAmount _of(Muscle muscle) => reps.byMuscle[muscle]!;

  /// The tones of the figure, by the largest amount that is drawn: a part or
  /// a muscle without parts. A muscle that only own exercises trained has no
  /// part to show it on, so it is coloured as a whole.
  ({Map<Muscle, MuscleTone> muscles, Map<MusclePart, MuscleTone> parts})
  get _tones {
    final amounts = <Object, double>{};
    for (final muscle in Muscle.values) {
      final parts = MusclePart.of(muscle);
      final trained = parts.any((part) => reps.byPart[part]!.value > 0);
      if (!trained) {
        amounts[muscle] = _of(muscle).value;
        continue;
      }
      for (final part in parts) {
        amounts[part] = reps.byPart[part]!.value;
      }
    }
    final tones = tonesFor(amounts);
    return (
      muscles: {
        for (final muscle in Muscle.values)
          muscle: tones[muscle] ?? MuscleTone.none,
      },
      parts: {
        for (final part in MusclePart.values)
          if (!tones.containsKey(part.muscle))
            part: tones[part] ?? MuscleTone.none,
      },
    );
  }

  /// Amounts and usual amounts share one scale.
  double get _scale => Muscle.values.fold(
    0,
    (top, muscle) =>
        max(top, max(_of(muscle).value, _of(muscle).usual?.high ?? 0)),
  );

  @override
  Widget build(BuildContext context) {
    // From 130% text on, the figure moves above the rows (TY7).
    final large = hasLargeText(context);
    return ZCard(
      padding: const EdgeInsets.fromLTRB(10, 14, 8, 12),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (large) {
            return Column(
              children: [
                _figure(context, _figureWidth),
                const SizedBox(height: _between),
                _rows(context),
              ],
            );
          }
          final room = constraints.maxWidth - _between - _rowsWidth;
          return Row(
            // The rows grow below the figure, which stays where it is.
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: _between,
            children: [
              _figure(context, min(_figureWidth, room)),
              Expanded(child: _rows(context)),
            ],
          );
        },
      ),
    );
  }

  Widget _figure(BuildContext context, double width) {
    final height = width * _figureHeight / _figureWidth;
    final tones = _tones;
    return SizedBox(
      width: width,
      height: height + _below,
      child: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: height,
            child: BodyFigure(
              shape: shape,
              side: controller.side,
              tones: tones.muscles,
              partTones: tones.parts,
              selected: controller.muscle,
              selectedPart: controller.part,
              onTap: controller.chooseOnFigure,
              onTapPart: controller.choosePartOnFigure,
              semanticLabel: [
                for (final muscle in Muscle.values)
                  '${muscle.label} ${repsCountText(_of(muscle).value)}',
              ].join(', '),
            ),
          ),
          Positioned(
            left: 0,
            bottom: 0,
            child: FigureTurnButton(
              side: controller.side,
              onTap: controller.turn,
            ),
          ),
          Positioned(
            right: 0,
            bottom: 0,
            child: ZInfoButton(
              label: volumeHelpTitle,
              onPressed: () => showVolumeHelp(
                context,
                usual: !_strips,
                weightUnit: controller.unit == VolumeUnit.kg
                    ? weightUnit.name
                    : null,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Six months and longer show how each muscle went instead of a gauge.
  bool get _strips => daysBack(frame) >= daysBack(Timeframe.months6);

  /// The most reps a week any muscle had in any block.
  double get _most =>
      reps.muscleBlocks.values.expand((values) => values).fold<double>(0, max);

  MuscleStrip _strip(List<double> values, double most) {
    final picked = controller.block;
    // After a change of the history there can be fewer blocks than before.
    final shown = picked != null && picked >= first && picked < values.length;
    return MuscleStrip(
      values: values.sublist(first),
      max: max(1, most),
      picked: shown ? picked - first : null,
      unit: reps.period?.name ?? 'week',
    );
  }

  Widget _rows(BuildContext context) {
    final scale = _scale;
    final most = _strips ? _most : 0.0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final muscle in Muscle.values)
          if (MusclePart.of(muscle).isEmpty)
            _row(muscle, scale, most)
          else
            _split(context, muscle, scale, most),
        if (!_strips) _key(context) else if (most > 0) _shades(context, most),
      ],
    );
  }

  MuscleRow _row(Muscle muscle, double scale, double most) => MuscleRow(
    muscle: muscle,
    reps: _of(muscle),
    max: scale,
    selected: controller.muscle == muscle,
    onTap: () => controller.chooseRow(muscle),
    strip: _strips ? _strip(reps.muscleBlocks[muscle]!, most) : null,
  );

  /// A split muscle with its parts, in one field while they show.
  Widget _split(
    BuildContext context,
    Muscle muscle,
    double scale,
    double most,
  ) {
    final open = controller.muscle == muscle;
    return Container(
      decoration: BoxDecoration(
        color: open ? context.z.fill : null,
        borderRadius: const BorderRadius.all(
          Radius.circular(ZSize.fieldCorner),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _row(muscle, scale, most),
          ZUnfold(
            open: open,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: _parts(muscle, scale, most),
            ),
          ),
        ],
      ),
    );
  }

  Widget _parts(Muscle muscle, double scale, double most) {
    final own = reps.ownByMuscle[muscle];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final part in MusclePart.of(muscle))
          PartRow(
            name: part.short,
            spoken: part.label,
            muscle: muscle,
            reps: reps.byPart[part]!,
            max: scale,
            selected: controller.part == part,
            onTap: () => controller.choosePart(part),
            strip: _strips ? _strip(reps.partBlocks[part]!, most) : null,
          ),
        if (own != null)
          PartRow(
            name: _ownName,
            spoken: _ownName,
            muscle: muscle,
            reps: own,
            max: scale,
            strip: _strips ? _strip(reps.ownBlocks[muscle]!, most) : null,
          ),
      ],
    );
  }

  static const _ownName = 'Your own exercises';

  /// What the tones of the strips mean, those of the figure.
  Widget _shades(BuildContext context, double most) => Padding(
    padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
    child: Row(
      spacing: 7,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 1,
          children: [
            for (final color in context.art.figure.heat)
              Container(
                width: 7,
                height: 12,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: const BorderRadius.all(Radius.circular(2)),
                ),
              ),
          ],
        ),
        Flexible(
          child: Text(
            '0 to ${repsCountText(most)}',
            style: ZText.tiny.copyWith(color: context.z.inkSoft),
          ),
        ),
      ],
    ),
  );

  /// What the two parts of a gauge are.
  Widget _key(BuildContext context) {
    final chart = context.art.chart;
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          _named(context, _amountName, color: context.z.accent, width: 8),
          if (Muscle.values.any((muscle) => _of(muscle).usual != null))
            _named(context, 'your usual', color: chart.usual, width: 18),
        ],
      ),
    );
  }

  /// What the mark of a gauge stands for.
  String get _amountName => controller.block != null
      ? 'chosen week'
      : frame == Timeframe.days7
      ? 'last ${frame.label}'
      : '${frame.blocks} week average';

  Widget _named(
    BuildContext context,
    String name, {
    required Color color,
    required double width,
  }) => Row(
    spacing: 8,
    children: [
      SizedBox(
        width: 18,
        child: Center(
          child: Container(
            width: width,
            height: width < 12 ? 14 : 12,
            decoration: BoxDecoration(
              color: color,
              borderRadius: width < 12
                  ? const BorderRadius.all(Radius.circular(3))
                  : const BorderRadius.all(Radius.circular(4)),
            ),
          ),
        ),
      ),
      Flexible(
        child: Text(
          name,
          style: ZText.small.copyWith(color: context.z.inkSoft),
        ),
      ),
    ],
  );
}
