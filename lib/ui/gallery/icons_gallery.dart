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
      for (final size in <double>[18, 20, 24, 48])
        for (final icon in ZIcon.values) ZGlyph(icon, size: size),
      for (final equipment in Equipment.values) EquipmentIcon(equipment),
      for (var mood = 1; mood <= 5; mood++) MoodFace(mood),
    ],
  );
}
