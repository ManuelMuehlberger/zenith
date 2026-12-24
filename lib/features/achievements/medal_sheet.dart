import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../theme/zenith_tokens.dart';
import '../../ui/charts.dart';
import '../../ui/controls.dart';
import '../../ui/surfaces.dart';
import 'achievement_data.dart';

const _medalSize = 208.0;

/// Room around the medal while it turns.
const _stage = 296.0;

/// A reached medal, large, to be turned.
// policy: allow-public-api opened by the achievements page.
void showMedalSheet(BuildContext context, Award award) => unawaited(
  showZSheet<void>(
    context,
    title: award.title,
    builder: (sheet) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Closer to its heading than the sheet puts content.
        Transform.translate(
          offset: const Offset(0, -4),
          child: Text(
            award.when,
            style: ZText.small.copyWith(color: sheet.z.inkSoft),
          ),
        ),
        SizedBox(
          height: _stage,
          child: Center(
            child: Medal(
              value: award.value,
              unit: award.unit,
              kind: award.kind,
              size: _medalSize,
              turn: -28,
              turnable: true,
            ),
          ),
        ),
      ],
    ),
    bottom: (sheet) =>
        ZButton('Done', onPressed: () => Navigator.of(sheet).pop()),
  ),
);
