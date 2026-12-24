import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../domain/insights.dart';
import '../../domain/muscle.dart';
import '../../domain/wording.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/figure.dart';
import '../../ui/surfaces.dart';
import 'muscle_row.dart';
import 'volume_controller.dart';

/// The figure beside the ten muscles.
class MuscleCard extends StatelessWidget {
  const MuscleCard({
    required this.sets,
    required this.shape,
    required this.controller,
    super.key,
  });

  /// Always in sets, whatever unit the chart shows.
  final VolumeReport sets;
  final FigureShape shape;
  final VolumeController controller;

  static const double _figureWidth = 171;
  static const double _figureHeight = 372;

  /// The turn button reaches below the feet.
  static const double _below = 30;

  /// Narrower than this, a muscle and its amount no longer fit on one line.
  static const double _rowsWidth = 140;
  static const double _between = 8;

  VolumeAmount _of(Muscle muscle) => sets.byMuscle[muscle]!;

  /// Amounts and usual amounts share one scale.
  double get _scale => Muscle.values.fold(
    0,
    (top, muscle) =>
        max(top, max(_of(muscle).value, _of(muscle).usual?.high ?? 0)),
  );

  @override
  Widget build(BuildContext context) {
    // From 130% text on, the figure moves above the rows (TY7).
    final large = MediaQuery.textScalerOf(context).scale(100) >= 130;
    return ZCard(
      padding: const EdgeInsets.fromLTRB(10, 14, 8, 12),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (large) {
            return Column(
              children: [
                _figure(_figureWidth),
                const SizedBox(height: _between),
                _rows(context),
              ],
            );
          }
          final room = constraints.maxWidth - _between - _rowsWidth;
          return Row(
            spacing: _between,
            children: [
              _figure(min(_figureWidth, room)),
              Expanded(child: _rows(context)),
            ],
          );
        },
      ),
    );
  }

  Widget _figure(double width) {
    final height = width * _figureHeight / _figureWidth;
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
              tones: tonesFor({
                for (final muscle in Muscle.values) muscle: _of(muscle).value,
              }),
              selected: controller.muscle,
              onTap: controller.chooseOnFigure,
              semanticLabel: [
                for (final muscle in Muscle.values)
                  '${muscle.label} ${countText(_of(muscle).value, 'set')}',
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
        ],
      ),
    );
  }

  Widget _rows(BuildContext context) {
    final scale = _scale;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final muscle in Muscle.values)
          MuscleRow(
            muscle: muscle,
            sets: _of(muscle),
            max: scale,
            selected: controller.muscle == muscle,
            onTap: () => controller.chooseRow(muscle),
          ),
        if (Muscle.values.any((muscle) => _of(muscle).usual != null))
          _key(context),
      ],
    );
  }

  Widget _key(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
    child: Row(
      spacing: 8,
      children: [
        Container(
          width: 18,
          height: 12,
          decoration: const BoxDecoration(
            color: ChartPalette.usual,
            borderRadius: BorderRadius.all(Radius.circular(4)),
          ),
        ),
        Flexible(
          child: Text(
            'your usual',
            style: ZText.small.copyWith(color: context.z.inkSoft),
          ),
        ),
      ],
    ),
  );
}
