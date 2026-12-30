import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../domain/exercise.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/dashes.dart';
import '../../ui/fold_row.dart';
import '../../ui/icons.dart';
import '../../ui/surfaces.dart';
import '../../ui/unfold.dart';

/// The equipment of an exercise, with its drawing.
class EquipmentRow extends StatelessWidget {
  const EquipmentRow(this.equipment, {super.key});
  final Equipment equipment;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Row(
      spacing: 14,
      children: [
        // The word beside it says the same.
        ExcludeSemantics(child: EquipmentIcon(equipment)),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(equipmentName(equipment), style: ZText.label),
              Text(
                'What you need',
                style: ZText.small.copyWith(color: context.z.inkSoft),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// The numbered instructions. With [onToggle] they fold away below their title,
/// for someone who has done the exercise before.
class StepsCard extends StatelessWidget {
  const StepsCard(this.steps, {this.open = true, this.onToggle, super.key});
  final List<String> steps;
  final bool open;
  final VoidCallback? onToggle;

  static const _title = 'How to';
  static const double _foldedHeight = 60;

  @override
  Widget build(BuildContext context) {
    final onToggle = this.onToggle;
    return ZCard(
      padding: EdgeInsets.symmetric(
        horizontal: ZSize.cardPadding,
        vertical: onToggle == null ? 8 : 0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (onToggle == null)
            Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 6),
              child: Semantics(
                header: true,
                child: const Text(_title, style: ZText.label),
              ),
            )
          else
            ZFoldRow(
              _title,
              open: open,
              onTap: onToggle,
              minHeight: _foldedHeight,
            ),
          ZUnfold(
            open: open || onToggle == null,
            child: Padding(
              padding: EdgeInsets.only(bottom: onToggle == null ? 0 : 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (index, step) in steps.indexed)
                    _step(context, index, step),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _step(BuildContext context, int index, String step) => MergeSemantics(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: MediaQuery.textScalerOf(context).scale(18),
            child: Text(
              '${index + 1}',
              style: ZText.heading.copyWith(height: 1),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(child: Text(step)),
        ],
      ),
    ),
  );
}

/// Where the chart of an exercise that was never done will be.
class ChartStartsCard extends StatelessWidget {
  const ChartStartsCard({super.key});

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: ZDashes(context.z.dashed),
    child: Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: ZSize.cardPadding + 2,
        vertical: 18,
      ),
      child: Text(
        'Your chart starts here with your first workout.',
        style: ZText.body.copyWith(color: context.z.inkSoft),
      ),
    ),
  );
}

/// What the user wrote down about an own exercise.
class NoteCard extends StatelessWidget {
  const NoteCard(this.note, {super.key});
  final String note;

  @override
  Widget build(BuildContext context) => ZCard(
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        Semantics(header: true, child: const Text('Notes', style: ZText.label)),
        Text(note),
      ],
    ),
  );
}

/// The picture of an own exercise. Beside the muscles it is as high as they are.
class PictureCard extends StatelessWidget {
  const PictureCard(this.path, {super.key});
  final String path;

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: 'Picture',
    child: ClipRRect(
      borderRadius: const BorderRadius.all(Radius.circular(ZSize.cardCorner)),
      child: DecoratedBox(
        decoration: BoxDecoration(gradient: context.z.steel),
        child: SizedBox(
          height: 200,
          width: double.infinity,
          child: Image.file(
            File(path),
            fit: BoxFit.cover,
            // A picture that is gone leaves its place with the sign for one.
            errorBuilder: (_, _, _) =>
                const Center(child: ZGlyph(ZIcon.picture, size: 64)),
          ),
        ),
      ),
    ),
  );
}
