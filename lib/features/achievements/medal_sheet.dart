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
        LayoutBuilder(
          builder: (context, box) => Center(
            child: TurningMedal(
              award.look,
              size: math.min(_medalSize, box.maxWidth),
              label: '${award.value} ${award.unit}',
            ),
          ),
        ),
      ],
    ),
    bottom: (sheet) =>
        ZButton('Done', onPressed: () => Navigator.of(sheet).pop()),
  ),
);
