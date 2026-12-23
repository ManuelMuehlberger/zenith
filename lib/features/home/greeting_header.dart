import 'package:material_ui/material_ui.dart';

import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/press.dart';

/// The greeting, the week against its goal and the circle to Profile.
class GreetingHeader extends StatelessWidget {
  const GreetingHeader({
    required this.greeting,
    required this.weekText,
    required this.initial,
    required this.onProfile,
    super.key,
  });
  final String greeting;
  final String weekText;
  final String initial;
  final VoidCallback onProfile;

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    return Container(
      constraints: const BoxConstraints(minHeight: ZSize.header),
      padding: const EdgeInsets.fromLTRB(20, 6, ZSize.margin, 6),
      child: Row(
        spacing: 8,
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 1,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    greeting,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: ZText.title.copyWith(color: z.ink),
                    textScaler: MediaQuery.textScalerOf(
                      context,
                    ).clamp(maxScaleFactor: 1.3),
                  ),
                ),
                Text(weekText, style: ZText.small.copyWith(color: z.inkSoft)),
              ],
            ),
          ),
          ZTap(
            label: 'Profile and settings',
            onTap: onProfile,
            corner: ZSize.headerButton / 2,
            child: Container(
              width: ZSize.headerButton,
              height: ZSize.headerButton,
              padding: const EdgeInsets.all(8),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: z.card,
                shape: BoxShape.circle,
                boxShadow: ZShadows.header,
              ),
              // The circle keeps its size, so large text shrinks to fit.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(initial, style: ZText.label.copyWith(color: z.ink)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
