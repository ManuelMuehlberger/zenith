import 'package:material_ui/material_ui.dart';

import '../../theme/zenith_tokens.dart';
import '../../ui/icons.dart';
import '../../ui/press.dart';

const _circle = 60.0;

/// Initial and name at the top of the page. A tap edits the profile.
class ProfileHead extends StatelessWidget {
  const ProfileHead({required this.name, required this.onTap, super.key});
  final String name;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    return ZTap(
      label: '$name, Edit profile',
      corner: ZSize.fieldCorner,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
        child: Row(
          children: [
            _initial(context),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(
                    name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: ZText.heading,
                  ),
                  Text(
                    'Edit profile',
                    style: ZText.small.copyWith(color: z.inkSoft),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            // The arrow sits a little above the middle of the circle.
            Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: ZGlyph(ZIcon.next, size: 18, color: z.inkSoft),
            ),
          ],
        ),
      ),
    );
  }

  Widget _initial(BuildContext context) => Container(
    width: _circle,
    height: _circle,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: context.z.selected,
    ),
    child: Text(
      name.isEmpty ? '' : name.characters.first.toUpperCase(),
      style: ZText.heading.copyWith(color: context.z.onSelected),
      // The circle does not grow with the text.
      textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
    ),
  );
}
