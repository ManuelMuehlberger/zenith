import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/icons.dart';
import '../../ui/press.dart';
import '../../ui/surfaces.dart';

/// Returns the path of a picture, or null when none was picked.
typedef PickImage = Future<String?> Function();

/// The library of the phone. A large picture is shrunk, as backups hold it.
/// Without the full metadata no access to the library is asked for.
Future<String?> pickFromLibrary({ImagePicker? picker}) async =>
    (await (picker ?? ImagePicker()).pickImage(
      source: ImageSource.gallery,
      maxWidth: 1200,
      maxHeight: 1200,
      imageQuality: 85,
      requestFullMetadata: false,
    ))?.path;

/// "Add a picture", or the chosen one with "Remove".
class PictureRow extends StatelessWidget {
  const PictureRow({
    required this.path,
    required this.onAdd,
    required this.onRemove,
    super.key,
  });
  final String? path;
  final VoidCallback onAdd;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) =>
      path == null ? _empty(context) : _chosen(context, path!);

  Widget _empty(BuildContext context) => ZTap(
    label: 'Add a picture',
    onTap: onAdd,
    corner: ZSize.cardCorner,
    child: Container(
      constraints: const BoxConstraints(minHeight: 60),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
      decoration: BoxDecoration(
        color: context.z.card,
        borderRadius: const BorderRadius.all(Radius.circular(ZSize.cardCorner)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Add a picture',
              style: ZText.label.copyWith(color: context.z.ink),
            ),
          ),
          ZGlyph(ZIcon.add, size: 20, stroke: 2.4, color: context.z.ink),
        ],
      ),
    ),
  );

  Widget _chosen(BuildContext context, String path) => ZCard(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    child: Row(
      spacing: 14,
      children: [
        ExcludeSemantics(
          child: ClipRRect(
            borderRadius: const BorderRadius.all(
              Radius.circular(ZSize.fieldCorner),
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(gradient: context.z.steel),
              child: SizedBox.square(
                dimension: 64,
                child: Image.file(
                  File(path),
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) =>
                      const Center(child: ZGlyph(ZIcon.picture, size: 26)),
                ),
              ),
            ),
          ),
        ),
        const Expanded(child: Text('Picture', style: ZText.name)),
        // On its own, or a screen reader reads the card as one button.
        Semantics(
          container: true,
          child: ZSmallButton('Remove', onPressed: onRemove),
        ),
      ],
    ),
  );
}
