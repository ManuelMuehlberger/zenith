import 'package:material_ui/material_ui.dart';

import '../../theme/zenith_tokens.dart';
import '../../ui/medals.dart';
import '../../ui/press.dart';
import 'achievement_data.dart';

const _medalSize = 104.0;
const _sides = 8.0;

/// A heading and its medals, three in a row. A reached one is a button.
// policy: allow-public-api a part of the achievements page.
class MedalSection extends StatelessWidget {
  const MedalSection({
    required this.title,
    required this.awards,
    required this.onOpen,
    super.key,
  });
  final String title;
  final List<Award> awards;
  final ValueChanged<Award> onOpen;

  @override
  Widget build(BuildContext context) {
    // Large text needs wider columns for the names (TY7).
    final columns = MediaQuery.textScalerOf(context).scale(100) >= 130 ? 2 : 3;
    return Padding(
      padding: const EdgeInsets.fromLTRB(_sides, 0, _sides, 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          Semantics(header: true, child: Text(title, style: ZText.label)),
          LayoutBuilder(
            builder: (context, box) => Wrap(
              runSpacing: 22,
              children: [
                for (final award in awards)
                  SizedBox(
                    // The hair less keeps a full row despite rounding.
                    width: box.maxWidth / columns - 0.01,
                    child: _tile(context, award),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _tile(BuildContext context, Award award) {
    final open = award.progress != null;
    final content = Column(
      spacing: 12,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: switch (award.progress) {
            null => Medal(award.look, size: _medalSize),
            final progress => OpenMedal(
              value: award.value,
              unit: award.unit,
              progress: progress,
              stripes: award.stripes,
              size: _medalSize,
            ),
          },
        ),
        Text(
          award.caption,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: ZText.smallStrong.copyWith(
            color: open ? context.z.inkSoft : context.z.ink,
          ),
        ),
      ],
    );
    if (open) {
      return Semantics(
        container: true,
        label: award.label,
        excludeSemantics: true,
        child: content,
      );
    }
    return ZTap(
      label: award.label,
      corner: ZSize.fieldCorner,
      onTap: () => onOpen(award),
      child: content,
    );
  }
}
