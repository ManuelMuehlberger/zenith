import 'package:material_ui/material_ui.dart';

import '../../domain/lighter.dart';
import '../../domain/time_away.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/surfaces.dart';

/// Above the exercises of the first workout after a break: how much less to
/// lift today.
class LighterCard extends StatelessWidget {
  const LighterCard({required this.offer, required this.onChoose, super.key});
  final Lighter offer;
  final ValueChanged<int> onChoose;

  @override
  Widget build(BuildContext context) => ZCard(
    surface: ZSurface.peach,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            'Start lighter?',
            style: ZText.title.copyWith(color: context.z.onPeach),
            textScaler: MediaQuery.textScalerOf(
              context,
            ).clamp(maxScaleFactor: 1.3),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 4, bottom: 14),
          child: Text(
            '${lastWorkedOutText(offer.days)}.',
            style: ZText.small.copyWith(color: context.z.onPeach),
          ),
        ),
        ZSegments<int>(
          onColor: true,
          choices: [
            for (final percent in lighterChoices)
              ZChoice(percent, percent == 0 ? 'As before' : '$percent% less'),
          ],
          selected: offer.percent,
          onChanged: onChoose,
        ),
      ],
    ),
  );
}
