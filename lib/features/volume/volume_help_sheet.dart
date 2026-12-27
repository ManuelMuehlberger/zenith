import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/surfaces.dart';

const volumeHelpTitle = 'How volume is counted';

/// What the amounts of the muscles are made of (VO1 to VO5). With [usual]
/// the gauges are shown, and [weightUnit] is set while the chart shows weight.
// policy: allow-public-api opened from the muscle card
void showVolumeHelp(
  BuildContext context, {
  required bool usual,
  String? weightUnit,
}) => unawaited(
  showZSheet<void>(
    context,
    title: volumeHelpTitle,
    builder: (_) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        for (final line in [
          'A set counts once, however many reps it has.',
          'The main muscle gets 1 set, each helping muscle half a set.',
          'Warm-ups and cardio do not count.',
          if (usual)
            'Your usual is the average of the four weeks before, '
                'about 15% either way.',
          if (weightUnit != null)
            'In $weightUnit, the chart adds up reps times weight, '
                'shared the same way.',
        ])
          Text(line, style: ZText.body),
        const SizedBox(height: 8),
      ],
    ),
    bottom: (sheet) =>
        ZButton('Done', onPressed: () => Navigator.of(sheet).pop()),
  ),
);
