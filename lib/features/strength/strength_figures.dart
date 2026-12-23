import 'package:material_ui/material_ui.dart';

import '../../domain/muscle.dart';
import '../../ui/controls.dart';
import '../../ui/figure.dart';
import '../../ui/surfaces.dart';

/// Front and back with the trained muscles lit, and one chip for each.
class StrengthFigures extends StatelessWidget {
  const StrengthFigures({
    required this.shape,
    required this.withData,
    required this.selected,
    required this.onFigure,
    required this.onChip,
    super.key,
  });
  final FigureShape shape;
  final Set<Muscle> withData;
  final Muscle? selected;
  final ValueChanged<Muscle> onFigure;
  final ValueChanged<Muscle?> onChip;

  static const double _width = 94;
  static const double _height = 204;
  static const double _between = 34;

  /// The chosen muscle alone, else all that have data.
  Set<Muscle> get _lit => selected == null ? withData : {selected!};

  String _label(String side) {
    final lit = [
      for (final muscle in Muscle.values)
        if (_lit.contains(muscle)) muscle.label,
    ].join(', ');
    return lit.isEmpty ? side : '$side: $lit';
  }

  Widget _figure(FigureSide side, String label) => SizedBox(
    width: _width,
    height: _height,
    child: BodyFigure(
      shape: shape,
      side: side,
      tones: {for (final muscle in _lit) muscle: MuscleTone.main},
      onTap: onFigure,
      onDark: true,
      semanticLabel: _label(label),
    ),
  );

  @override
  Widget build(BuildContext context) => ZCard(
    surface: ZSurface.night,
    padding: const EdgeInsets.fromLTRB(0, 16, 0, 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: _between,
          children: [
            _figure(FigureSide.front, 'Front of the body'),
            _figure(FigureSide.back, 'Back of the body'),
          ],
        ),
        ZChips<Muscle?>(
          choices: [
            const ZChoice(null, 'All'),
            for (final muscle in Muscle.values)
              if (withData.contains(muscle) || muscle == selected)
                ZChoice(muscle, muscle.label),
          ],
          selected: selected,
          onChanged: onChip,
          onDark: true,
          padding: const EdgeInsets.symmetric(horizontal: 14),
        ),
      ],
    ),
  );
}
