import 'package:material_ui/material_ui.dart';

import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/awards.dart';
import '../../ui/medals.dart';
import '../../ui/press.dart';
import '../../ui/surfaces.dart';
import 'medal_grid.dart';

const _newestSize = 190.0;

/// The medal reached last, large, on the colour of its medal.
// policy: allow-public-api the top card of the achievements page.
class NewestCard extends StatelessWidget {
  const NewestCard({required this.award, required this.onOpen, super.key});

  /// A reached one.
  final Award award;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final look = award.look!;
    final z = context.z;
    final (ink, soft) = switch (look.ground) {
      MedalGround.peach => (z.onPeach, z.onSteelSoft),
      MedalGround.steel => (z.ink, z.onSteelSoft),
      MedalGround.gold => (z.ink, z.onGoldSoft),
    };
    return ZTap(
      label: 'Newest medal, ${award.title}, ${award.line}',
      corner: ZSize.cardCorner,
      onTap: onOpen,
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
        decoration: medalGround(
          look.ground,
          ZSize.cardCorner,
          tones: context.art.medals,
        ),
        child: Column(
          children: [
            Medal(look, size: _newestSize),
            const SizedBox(height: 14),
            Text(
              award.title,
              textAlign: TextAlign.center,
              style: ZText.heading.copyWith(color: ink),
            ),
            const SizedBox(height: 4),
            Text(
              award.line,
              textAlign: TextAlign.center,
              style: ZText.small.copyWith(color: soft),
            ),
          ],
        ),
      ),
    );
  }
}

/// One kind of medals: its name, the way to all of them and a row of them.
// policy: allow-public-api a card of the achievements page.
class KindCard extends StatelessWidget {
  const KindCard({
    required this.title,
    required this.awards,
    required this.onOpen,
    this.note,
    this.all,
    this.onAll,
    this.below,
    super.key,
  });
  final String title;

  /// A soft line below the title.
  final String? note;
  final List<Award> awards;
  final ValueChanged<Award> onOpen;

  /// The number of reached ones, when not all are shown.
  final int? all;
  final VoidCallback? onAll;

  /// Under the medals.
  final Widget? below;

  @override
  Widget build(BuildContext context) => ZCard(
    // The heading is as high as a tap target.
    padding: const EdgeInsets.fromLTRB(18, 6, 18, 18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: ZSize.touch),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            runAlignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              Semantics(header: true, child: Text(title, style: ZText.label)),
              if (all != null) _all(context),
            ],
          ),
        ),
        if (note case final note?) ...[
          Text(note, style: ZText.small.copyWith(color: context.z.inkSoft)),
          const SizedBox(height: 12),
        ] else
          const SizedBox(height: 2),
        MedalGrid(awards: awards, onOpen: onOpen),
        if (below case final below?) ...[const SizedBox(height: 16), below],
      ],
    ),
  );

  Widget _all(BuildContext context) => ZTap(
    label: 'All $all, $title',
    corner: ZSize.iconCorner,
    onTap: onAll,
    child: ConstrainedBox(
      constraints: const BoxConstraints(
        minWidth: ZSize.touch,
        minHeight: ZSize.touch,
      ),
      child: Align(
        alignment: Alignment.centerRight,
        widthFactor: 1,
        heightFactor: 1,
        child: Text(
          'All $all',
          style: ZText.small.copyWith(color: context.z.inkSoft),
        ),
      ),
    ),
  );
}
