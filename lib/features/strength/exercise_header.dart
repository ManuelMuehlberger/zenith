import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../domain/insights.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/icons.dart';
import '../../ui/navigation.dart';
import '../../ui/press.dart';

/// Back, the name, which opens the other lifts, and the timeframe. The header
/// of `lib/ui/` cannot make its title a button.
class ExerciseHeader extends StatelessWidget {
  const ExerciseHeader({
    required this.name,
    required this.frame,
    required this.onChoose,
    required this.onFrame,
    super.key,
  });
  final String name;
  final Timeframe frame;
  final VoidCallback onChoose;
  final ValueChanged<Timeframe> onFrame;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: ZSize.header),
    padding: const EdgeInsets.fromLTRB(6, 6, ZSize.margin, 6),
    child: Row(
      children: [
        ZIconButton(
          ZIcon.back,
          label: 'Back',
          onPressed: () => unawaited(Navigator.of(context).maybePop()),
        ),
        const SizedBox(width: 2),
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            heightFactor: 1,
            child: _title(context),
          ),
        ),
        ZTimeframeButton(value: frame, onChanged: onFrame),
      ],
    ),
  );

  Widget _title(BuildContext context) => ZTap(
    label: 'Choose another lift',
    value: name,
    onTap: onChoose,
    corner: ZSize.iconCorner,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: ZSize.headerButton),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 4,
        children: [
          Flexible(
            child: Text(
              name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: ZText.heading.copyWith(color: context.z.ink),
              textScaler: MediaQuery.textScalerOf(
                context,
              ).clamp(maxScaleFactor: 1.3),
            ),
          ),
          ZGlyph(ZIcon.down, size: 22, color: context.z.ink),
        ],
      ),
    ),
  );
}
