import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/medals.dart';
import '../../ui/surfaces.dart';
import 'achievement_data.dart';

const _medalSize = 320.0;

/// A reached medal, large, to be turned.
// policy: allow-public-api opened by the achievements pages.
void showMedalSheet(BuildContext context, Award award) => unawaited(
  showZSheet<void>(
    context,
    title: award.title,
    builder: (_) => _Content(award),
    bottom: (sheet) =>
        ZButton('Done', onPressed: () => Navigator.of(sheet).pop()),
  ),
);

class _Content extends StatelessWidget {
  const _Content(this.award);
  final Award award;

  @override
  Widget build(BuildContext context) {
    final soft = ZText.small.copyWith(color: context.z.inkSoft);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (award.about.isNotEmpty)
          // Closer to its heading than the sheet puts content.
          Transform.translate(
            offset: const Offset(0, -2),
            child: Text(award.about, style: soft),
          ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, box) => Center(
            child: TurningMedal(
              award.look!,
              before: award.before,
              size: math.min(_medalSize, box.maxWidth),
              label: award.medalLabel,
            ),
          ),
        ),
        const SizedBox(height: 14),
        Divider(height: 1, thickness: 1, color: context.z.line),
        Padding(
          padding: const EdgeInsets.only(top: 16, bottom: 20),
          child: Row(
            spacing: 12,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 4,
                  children: [
                    Text(award.big, style: ZText.title),
                    if (award.under.isNotEmpty) Text(award.under, style: soft),
                  ],
                ),
              ),
              if (award.gain case final gain?) ZChangePill(gain, better: true),
            ],
          ),
        ),
      ],
    );
  }
}
