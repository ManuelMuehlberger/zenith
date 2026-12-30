import 'package:material_ui/material_ui.dart';

import '../../domain/exercise.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/icons.dart';
import '../../ui/press.dart';
import '../../ui/text_scale.dart';

/// `Lats, machine` with a known part, else `Quads, barbell`, `Cardio, machine`,
/// or `Barbell` without a known muscle.
String exerciseLine(ExerciseInfo exercise) {
  final group = exercise.kind == ExerciseKind.cardio
      ? 'Cardio'
      : exercise.part?.label ?? exercise.main?.label;
  return group == null
      ? equipmentName(exercise.equipment)
      : '$group, ${exercise.equipment.name}';
}

/// One exercise of the list. With [added] not null it has the mark that adds
/// it or takes it out again. [onInfo] adds the button that explains it. Without
/// [onTap] it cannot be chosen. [detail] takes the place of the second line.
class ExerciseRow extends StatelessWidget {
  const ExerciseRow({
    required this.exercise,
    required this.onTap,
    this.added,
    this.onInfo,
    this.detail,
    super.key,
  });
  final ExerciseInfo exercise;
  final VoidCallback? onTap;
  final String? detail;
  final bool? added;
  final VoidCallback? onInfo;

  static const double _height = 68;

  /// A little above 130%, up to which names have two lines.
  static const _usualScale = 1.35;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: _main(context)),
      if (onInfo case final onInfo?)
        ZInfoButton(label: 'About ${exercise.name}', onPressed: onInfo),
      if (added case final added?) _mark(context, added),
    ],
  );

  Widget _main(BuildContext context) {
    final line = exerciseLine(exercise);
    final detail = this.detail;
    return ZTap(
      label: '${exercise.name}, $line${detail == null ? '' : ', $detail'}',
      selected: added,
      onTap: onTap,
      corner: ZSize.iconCorner,
      child: Container(
        constraints: const BoxConstraints(minHeight: _height),
        padding: const EdgeInsets.fromLTRB(14, 10, 0, 10),
        child: Row(
          children: [
            EquipmentIcon(exercise.equipment),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    exercise.name,
                    // With large text two lines end before the variants differ.
                    maxLines: textScaleOf(context) > _usualScale ? 4 : 2,
                    overflow: TextOverflow.ellipsis,
                    style: ZText.name.copyWith(
                      color: onTap == null ? context.z.inkSoft : context.z.ink,
                    ),
                  ),
                  Text(
                    detail ?? line,
                    maxLines: textScaleOf(context) > _usualScale ? 4 : 2,
                    overflow: TextOverflow.ellipsis,
                    style: ZText.small.copyWith(color: context.z.inkSoft),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _mark(BuildContext context, bool added) => ZTap(
    label: '${added ? 'Take out' : 'Add'} ${exercise.name}',
    onTap: onTap,
    corner: 24,
    child: SizedBox(
      width: 52,
      height: 48,
      child: Align(
        alignment: Alignment.centerLeft,
        child: Container(
          width: 32,
          height: 32,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: added ? context.z.accent : context.z.fill,
          ),
          child: ZGlyph(
            added ? ZIcon.check : ZIcon.add,
            size: 18,
            stroke: added ? 3 : 2.6,
            color: added ? context.z.onAccent : context.z.ink,
          ),
        ),
      ),
    ),
  );
}
