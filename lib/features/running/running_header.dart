import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/icons.dart';

/// Minimise and Finish, with the progress line below. The name and the time
/// between them are drawn above, because they come out of the large cover.
class RunningHeader extends StatelessWidget {
  const RunningHeader({
    required this.height,
    required this.progress,
    required this.onFinish,
    super.key,
  });

  /// The height of the row with the buttons.
  final double height;
  final Widget progress;
  final VoidCallback onFinish;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SizedBox(
        height: height,
        child: Padding(
          padding: const EdgeInsets.only(left: 6, right: ZSize.margin),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              ZIconButton(
                ZIcon.minimise,
                label: 'Minimise workout',
                onPressed: () => unawaited(Navigator.of(context).maybePop()),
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
