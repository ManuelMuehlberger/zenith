import 'package:material_ui/material_ui.dart';

import '../../domain/muscle.dart';
import '../figure.dart';

/// Every state of the components in figure.dart.
class FigureGallery extends StatefulWidget {
  const FigureGallery({super.key});

  @override
  State<FigureGallery> createState() => _FigureGalleryState();
}

class _FigureGalleryState extends State<FigureGallery> {
  Muscle? _selected;

  @override
  Widget build(BuildContext context) {
    final tones = tonesFor({
      for (final muscle in Muscle.values) muscle: muscle.index.toDouble(),
    });
    return Row(
      spacing: 10,
      children: [
        for (final side in FigureSide.values)
          Expanded(
            child: BodyFigure(
              shape: FigureShape.female,
              side: side,
              tones: tones,
              selected: _selected,
              onTap: (muscle) => setState(() => _selected = muscle),
              semanticLabel: 'The ${side.name} of the body',
            ),
          ),
      ],
    );
  }
}
