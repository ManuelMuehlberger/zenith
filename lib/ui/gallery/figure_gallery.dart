import 'package:material_ui/material_ui.dart';

import '../../domain/muscle.dart';
import '../../theme/zenith_tokens.dart';
import '../figure.dart';

/// Every state of the components in figure.dart.
class FigureGallery extends StatefulWidget {
  const FigureGallery({super.key});

  @override
  State<FigureGallery> createState() => _FigureGalleryState();
}

class _FigureGalleryState extends State<FigureGallery> {
  static const _roles = {
    Muscle.quads: MuscleTone.main,
    Muscle.glutes: MuscleTone.helper,
    Muscle.core: MuscleTone.helper,
  };

  Muscle? _selected;
  var _side = FigureSide.front;

  static String _nameOf(FigureShape shape, FigureSide side) =>
      '${side.name} of the ${shape.name} body';

  Widget _volume(Map<Muscle, MuscleTone> tones) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Center(
        child: SizedBox(
          height: 372,
          child: BodyFigure(
            shape: FigureShape.female,
            side: _side,
            tones: tones,
            selected: _selected,
            onTap: (muscle) =>
                setState(() => _selected = muscle == _selected ? null : muscle),
            semanticLabel: 'Volume, ${_nameOf(FigureShape.female, _side)}',
          ),
        ),
      ),
      FigureTurnButton(
        side: _side,
        onTap: () => setState(
          () => _side = _side == FigureSide.front
              ? FigureSide.back
              : FigureSide.front,
        ),
      ),
    ],
  );

  Widget _pair(
    FigureShape shape,
    Map<Muscle, MuscleTone> tones, {
    bool onDark = false,
  }) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    spacing: 30,
    children: [
      for (final side in FigureSide.values)
        SizedBox(
          height: 204,
          child: BodyFigure(
            shape: shape,
            side: side,
            tones: tones,
            onDark: onDark,
            semanticLabel: '${_nameOf(shape, side)}${onDark ? ' on dark' : ''}',
          ),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final tones = tonesFor({
      for (final muscle in Muscle.values) muscle: muscle.index.toDouble(),
    });
    final all = {for (final muscle in Muscle.values) muscle: MuscleTone.main};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        _volume(tones),
        _pair(FigureShape.male, tones),
        _pair(FigureShape.female, _roles),
        DecoratedBox(
          decoration: BoxDecoration(gradient: context.z.night),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: _pair(FigureShape.male, all, onDark: true),
          ),
        ),
      ],
    );
  }
}
