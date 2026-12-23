import 'package:material_ui/material_ui.dart';

import '../../domain/exercise.dart';
import '../icons.dart';

/// Every state of the components in icons.dart.
class IconsGallery extends StatelessWidget {
  const IconsGallery({super.key});

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final icon in ZIcon.values) ZGlyph(icon),
      for (final equipment in Equipment.values) EquipmentIcon(equipment),
      for (var mood = 1; mood <= 5; mood++) MoodFace(mood),
    ],
  );
}
