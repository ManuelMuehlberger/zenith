import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/icons.dart';

/// The header of an exercise. Its name is a heading, smaller than the page
/// title of `ZHeader`.
class InfoHeader extends StatelessWidget {
  const InfoHeader({required this.name, this.trailing, super.key});
  final String name;
  final Widget? trailing;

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
          child: Semantics(
            header: true,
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
        ),
        ?trailing,
      ],
    ),
  );
}
