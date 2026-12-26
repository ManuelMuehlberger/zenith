import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../domain/muscle.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/figure.dart';
import '../../ui/press.dart';
import '../../ui/surfaces.dart';
import '../../ui/text_scale.dart';
import 'own_exercise_controller.dart';

/// Which muscle a tap sets, both sides of the figure to tap on, and a hint.
class MusclePicker extends StatelessWidget {
  const MusclePicker({
    required this.controller,
    required this.shape,
    super.key,
  });
  final OwnExerciseController controller;
  final FigureShape shape;

  @override
  Widget build(BuildContext context) {
    final helpers = controller.helpers.map((m) => m.label).join(', ');
    final slots = [
      _Slot(
        title: 'Main muscle',
        value: controller.main?.label ?? 'Not chosen',
        dot: FigurePalette.main,
        selected: controller.mode == TapMode.main,
        onTap: () => controller.mode = TapMode.main,
      ),
      _Slot(
        title: 'Helping muscles',
        value: helpers.isEmpty ? 'None' : helpers,
        dot: context.art.figure.helper,
        selected: controller.mode == TapMode.help,
        onTap: () => controller.mode = TapMode.help,
      ),
    ];
    // Large words need the whole width (TY7).
    final stacked = hasLargeText(context);
    return ZCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (stacked)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 6,
              children: slots,
            )
          else
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 6,
                children: [for (final slot in slots) Expanded(child: slot)],
              ),
            ),
          const SizedBox(height: 14),
          LayoutBuilder(builder: _figures),
          const SizedBox(height: 8),
          Semantics(
            liveRegion: true,
            child: Text(
              controller.hint,
              textAlign: TextAlign.center,
              style: ZText.small.copyWith(color: context.z.inkSoft),
            ),
          ),
        ],
      ),
    );
  }

  /// 140 by 304 each, smaller where the card is too narrow for two.
  Widget _figures(BuildContext context, BoxConstraints constraints) {
    final width = math.min(140.0, (constraints.maxWidth - 20) / 2);
    final tones = {
      ?controller.main: MuscleTone.main,
      for (final muscle in controller.helpers) muscle: MuscleTone.helper,
    };
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: 20,
      children: [
        for (final side in FigureSide.values)
          SizedBox(
            width: width,
            height: width * 304 / 140,
            child: BodyFigure(
              shape: shape,
              side: side,
              tones: tones,
              onTap: controller.tapMuscle,
              semanticLabel:
                  '${side == FigureSide.front ? 'Front' : 'Back'} of the body, '
                  'tap a muscle',
            ),
          ),
      ],
    );
  }
}

/// One of the two things a tap can set, with what it is set to.
class _Slot extends StatelessWidget {
  const _Slot({
    required this.title,
    required this.value,
    required this.dot,
    required this.selected,
    required this.onTap,
  });
  final String title;
  final String value;
  final Color dot;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    return ZTap(
      label: title,
      value: value,
      selected: selected,
      onTap: onTap,
      corner: ZSize.fieldCorner,
      child: Container(
        constraints: const BoxConstraints(minHeight: 60),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? z.selected : z.fill,
          borderRadius: const BorderRadius.all(
            Radius.circular(ZSize.fieldCorner),
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 2,
          children: [
            Row(
              spacing: 7,
              children: [
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: dot,
                    borderRadius: const BorderRadius.all(Radius.circular(4)),
                  ),
                ),
                Flexible(
                  child: Text(
                    title,
                    style: ZText.tiny.copyWith(
                      color: selected ? z.onSelectedSoft : z.inkSoft,
                    ),
                  ),
                ),
              ],
            ),
            Text(
              value,
              style: ZText.smallStrong.copyWith(
                color: selected ? z.onSelected : z.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
