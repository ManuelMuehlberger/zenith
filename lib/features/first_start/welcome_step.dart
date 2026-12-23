import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/surfaces.dart';
import 'welcome_art.dart';

/// The first page: the name of the app, start or restore.
// policy: allow-public-api a step of the first start.
class WelcomeStep extends StatelessWidget {
  const WelcomeStep({
    required this.onStart,
    required this.onRestore,
    super.key,
  });
  final VoidCallback onStart;
  final VoidCallback onRestore;

  /// The share of the room above the buttons that the picture takes, 488 high
  /// on the screen of the design.
  static const _artShare = 488 / 702;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.z.page,
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  WelcomeArt(height: math.min(488, box.maxHeight * _artShare)),
                  _words(context),
                ],
              ),
            ),
          ),
        ),
        ZNoteFloor(child: _buttons(context)),
      ],
    ),
  );

  Widget _words(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 30, 24, 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 10,
      children: [
        Semantics(
          header: true,
          child: Text(
            'Zenith',
            style: ZText.number,
            textScaler: MediaQuery.textScalerOf(
              context,
            ).clamp(maxScaleFactor: 1.3),
          ),
        ),
        const Text('Your workouts stay on this phone.', style: ZText.body),
      ],
    ),
  );

  Widget _buttons(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      14,
      0,
      14,
      math.max(22, MediaQuery.paddingOf(context).bottom),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        ZButton('Get started', onPressed: onStart),
        ZButton(
          'Restore a backup',
          kind: ZButtonKind.quiet,
          onPressed: onRestore,
        ),
      ],
    ),
  );
}
