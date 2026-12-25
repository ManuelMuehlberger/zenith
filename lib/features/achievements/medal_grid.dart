import 'package:material_ui/material_ui.dart';

import '../../theme/zenith_tokens.dart';
import '../../ui/medals.dart';
import '../../ui/press.dart';
import 'achievement_data.dart';

const _medalSize = 100.0;
const _columnGap = 8.0;

/// Medals three in a row with their captions. A reached one is a button.
// policy: allow-public-api a part of both achievements pages.
class MedalGrid extends StatelessWidget {
  const MedalGrid({required this.awards, required this.onOpen, super.key});
  final List<Award> awards;
  final ValueChanged<Award> onOpen;

  /// Large text needs wider columns for the names (TY7).
  static bool _large(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(100) >= 130;

  static int _columns(BuildContext context) => _large(context) ? 2 : 3;

  /// [awards] cut into rows, for a page that builds them one by one.
  static List<List<Award>> rows(BuildContext context, List<Award> awards) => [
    for (var i = 0; i < awards.length; i += _columns(context))
      awards.skip(i).take(_columns(context)).toList(),
  ];

  @override
  Widget build(BuildContext context) {
    final columns = _columns(context);
    return LayoutBuilder(
      builder: (context, box) => Wrap(
        spacing: _columnGap,
        runSpacing: 18,
        children: [
          for (final award in awards)
            SizedBox(
              // The hair less keeps a full row despite rounding.
              width:
                  (box.maxWidth - (columns - 1) * _columnGap) / columns - 0.01,
              child: _tile(context, award, _large(context) ? 4 : 2),
            ),
        ],
      ),
    );
  }

  Widget _tile(BuildContext context, Award award, int lines) {
    final soft = context.z.inkSoft;
    final content = Column(
      spacing: 8,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: switch (award.look) {
            final look? => Medal(look, size: _medalSize),
            null => OpenMedal(
              value: award.value,
              unit: award.unit,
              progress: award.progress,
              stripes: award.stripes,
              size: _medalSize,
            ),
          },
        ),
        Column(
          children: [
            Text(
              award.caption,
              textAlign: TextAlign.center,
              maxLines: lines,
              overflow: TextOverflow.ellipsis,
              style: ZText.smallStrong.copyWith(
                color: award.open ? soft : context.z.ink,
              ),
            ),
            if (award.detail.isNotEmpty)
              Text(
                award.detail,
                textAlign: TextAlign.center,
                style: ZText.small.copyWith(color: soft),
              ),
          ],
        ),
      ],
    );
    if (award.open) {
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
