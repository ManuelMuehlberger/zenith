import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../theme/zenith_tokens.dart';
import '../../ui/icons.dart';
import '../../ui/surfaces.dart';

/// The numbered instructions.
class StepsCard extends StatelessWidget {
  const StepsCard(this.steps, {super.key});
  final List<String> steps;

  @override
  Widget build(BuildContext context) => ZCard(
    padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: const Text('How to', style: ZText.label),
        ),
        const SizedBox(height: 6),
        for (final (index, step) in steps.indexed)
          MergeSemantics(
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
          ),
      ],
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

/// The picture of an own exercise.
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
