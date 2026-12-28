import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/icons.dart';

/// Minimise and Finish, with the progress line below. The name and the time
/// between them are drawn above, because they come out of the large cover.
/// [middle] is the way back, which takes their place.
class RunningHeader extends StatelessWidget {
  const RunningHeader({
    required this.height,
    required this.progress,
    required this.onFinish,
    this.middle,
    super.key,
  });

  /// The height of the row with the buttons.
  final double height;
  final Widget progress;
  final VoidCallback onFinish;
  final Widget? middle;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SizedBox(
        height: height,
        child: Padding(
          padding: const EdgeInsets.only(left: 6, right: ZSize.margin),
          child: Row(
            children: [
              ZIconButton(
                ZIcon.minimise,
                label: 'Minimise workout',
                onPressed: () => unawaited(Navigator.of(context).maybePop()),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(left: 4, right: 8),
                  child: middle ?? const SizedBox.shrink(),
                ),
              ),
              ZSmallButton(
                'Finish',
                kind: ZSmallKind.raised,
                onPressed: onFinish,
              ),
            ],
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(ZSize.margin, 2, ZSize.margin, 10),
        child: progress,
      ),
    ],
  );
}

/// The line, its gaps and nothing else, below the row of the header.
const progressHeight = 20.0;
