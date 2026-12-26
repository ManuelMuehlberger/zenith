import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/zenith_theme.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/awards.dart';
import '../../ui/controls.dart';
import '../../ui/medals.dart';

const _medalSize = 325.0;

/// The one small line below the name, as the medal's sheet has it.
String _line(Award award) => switch (award.kind) {
  AwardKind.bodyWeight => '${award.about}, ${award.big}',
  // "since August"
  AwardKind.workouts =>
    '${award.about[0].toLowerCase()}${award.about.substring(1)}',
  _ => award.about,
};

/// A medal just reached, large on a dark screen. Back does what "Continue"
/// does, the workout is saved by now.
// policy: allow-public-api the last screen of Finish.
class NewMedalView extends StatelessWidget {
  const NewMedalView({
    required this.award,
    required this.onContinue,
    super.key,
  });

  /// A reached one.
  final Award award;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) onContinue();
    },
    child: AnnotatedRegion<SystemUiOverlayStyle>(
      // Dark in both appearances.
      value: zenithBars(Brightness.dark),
      child: Scaffold(
        backgroundColor: context.z.training,
        body: DecoratedBox(
          // A little light behind the medal.
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(0, -0.2),
              colors: [context.z.trainingRaised, context.z.training],
            ),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [
                  Expanded(child: _content(context)),
                  // White in both appearances, like on orange.
                  ZButton(
                    'Continue',
                    kind: ZButtonKind.second,
                    onColor: true,
                    onOrange: true,
                    onPressed: onContinue,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _content(BuildContext context) => LayoutBuilder(
    builder: (context, box) => SingleChildScrollView(
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: box.maxHeight),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TurningMedal(
              award.look!,
              size: math.min(_medalSize, box.maxWidth),
              label: award.medalLabel,
            ),
            const SizedBox(height: 24),
            Semantics(
              header: true,
              child: Text(
                award.title,
                textAlign: TextAlign.center,
                style: ZText.title.copyWith(color: context.z.onNight),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _line(award),
              textAlign: TextAlign.center,
              style: ZText.small.copyWith(color: context.z.onNightSoft),
            ),
          ],
        ),
      ),
    ),
  );
}
