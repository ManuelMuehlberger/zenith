import 'package:material_ui/material_ui.dart';

import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import 'medal_look.dart';
import 'medal_picture.dart';

/// A reached medal as a still picture. It takes [size] in the layout, the
/// shadow hangs over. Without a [label] screen readers pass it by.
// policy: allow-public-api redesign contract
class Medal extends StatelessWidget {
  const Medal(
    this.look, {
    required this.size,
    this.label,
    this.shadow = true,
    super.key,
  });
  final MedalLook look;
  final double size;
  final String? label;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final whole = size + 2 * MedalPicture.marginFor(shadow: shadow);
    final picture = SizedBox.square(
      dimension: size,
      child: OverflowBox(
        maxWidth: whole,
        maxHeight: whole,
        child: Image(
          image: MedalPicture(
            look,
            size: size,
            pixelRatio: MediaQuery.devicePixelRatioOf(context),
            shadow: shadow,
            shadows: context.art.shadows,
          ),
          width: whole,
          height: whole,
          excludeFromSemantics: true,
          errorBuilder: (_, _, _) => Center(child: FlatMedal(look, size: size)),
        ),
      ),
    );
    final label = this.label;
    if (label == null) return ExcludeSemantics(child: picture);
    return Semantics(
      container: true,
      image: true,
      label: label,
      excludeSemantics: true,
      child: picture,
    );
  }
}

/// What is left of a medal where its shader cannot be loaded.
// policy: allow-public-api part of the medal component.
class FlatMedal extends StatelessWidget {
  const FlatMedal(this.look, {required this.size, super.key});
  final MedalLook look;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    padding: EdgeInsets.all(size * .14),
    decoration: BoxDecoration(color: look.mainTone, shape: BoxShape.circle),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        look.number,
        textScaler: TextScaler.noScaling,
        style: ZText.number.copyWith(
          fontSize: size * .28,
          color: look.numberInk,
        ),
      ),
    ),
  );
}
