import 'package:material_ui/material_ui.dart';

import '../../domain/cover.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';

/// How far down the page the colour of the cover reaches.
const _reach = 330.0;

/// The ground of the running workout page at [y] below its top, for what has to
/// paint over it.
// policy: allow-public-api the window of the page fades into it
Color pageGround(BuildContext context, CoverColor color, double y) =>
    Color.lerp(
      context.art.running.coverTints[color.index],
      context.z.page,
      (y / _reach).clamp(0, 1),
    )!;

/// The colour of the cover of the workout, fading from the top of the page into
/// its ground. It lies behind everything and takes no touches.
// policy: allow-public-api part of the running workout page
class PageTint extends StatelessWidget {
  const PageTint({required this.color, super.key});
  final CoverColor color;

  @override
  Widget build(BuildContext context) {
    final tint = context.art.running.coverTints[color.index];
    return Positioned(
      left: 0,
      right: 0,
      top: 0,
      height: _reach,
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [tint, tint.withValues(alpha: 0)],
            ),
          ),
        ),
      ),
    );
  }
}
