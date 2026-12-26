import 'package:material_ui/material_ui.dart';

import '../theme/zenith_tokens.dart';
import 'icons.dart';
import 'press.dart';

/// The five faces side by side, on Finish and in the sheet of a past workout.
/// Tapping the chosen face again takes it back.
class MoodFaces extends StatelessWidget {
  const MoodFaces({required this.selected, required this.onChanged, super.key});

  /// 1 (Bad) to 5 (Great), or null.
  final int? selected;
  final ValueChanged<int?> onChanged;

  static const _size = 56.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      // Five stay side by side on the narrowest screens.
      final size = (constraints.maxWidth / 5 - 4).clamp(ZSize.touch, _size);
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          for (var face = 1; face <= 5; face++) _face(context, face, size),
        ],
      );
    },
  );

  Widget _face(BuildContext context, int face, double size) {
    final chosen = face == selected;
    final z = context.z;
    return ZTap(
      label: moodWord(face),
      selected: chosen,
      corner: size / 2,
      onTap: () => onChanged(chosen ? null : face),
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: chosen ? z.selected : z.fill,
        ),
        child: DefaultTextStyle.merge(
          style: ZText.body.copyWith(color: chosen ? z.onSelected : z.ink),
          child: MoodFace(face),
        ),
      ),
    );
  }
}
