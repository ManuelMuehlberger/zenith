import 'package:material_ui/material_ui.dart';

import '../../theme/zenith_tokens.dart';
import '../press.dart';

/// One of a few choices below a picker.
class ChoicePill extends StatelessWidget {
  const ChoicePill(
    this.label, {
    required this.chosen,
    required this.onTap,
    super.key,
  });
  final String label;
  final bool chosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    return ZTap(
      label: label,
      selected: chosen,
      corner: 22,
      onTap: onTap,
      child: Container(
        height: ZSize.touch,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        alignment: Alignment.center,
        decoration: ShapeDecoration(
          color: chosen ? z.selected : z.page,
          shape: const StadiumBorder(),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            style: ZText.smallStrong.copyWith(
              color: chosen ? z.onSelected : z.ink,
            ),
          ),
        ),
      ),
    );
  }
}
