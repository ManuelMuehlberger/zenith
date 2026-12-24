import 'dart:async';

import 'package:logging/logging.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/plan.dart';
import '../domain/stores.dart';
import '../theme/zenith_tokens.dart';
import 'controls.dart';
import 'press.dart';
import 'surfaces.dart';

/// Takes the place of the workouts while there is none, on Home and Workouts.
class FirstWorkoutCard extends StatelessWidget {
  const FirstWorkoutCard({
    required this.plans,
    required this.onCreate,
    super.key,
  });
  final PlanStore plans;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) => ZCard(
    surface: ZSurface.orange,
    padding: const EdgeInsets.fromLTRB(14, 20, 14, 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Semantics(
            header: true,
            child: Text(
              'Create your first workout',
              style: ZText.title,
              textScaler: MediaQuery.textScalerOf(
                context,
              ).clamp(maxScaleFactor: 1.3),
            ),
          ),
        ),
        const SizedBox(height: 18),
        ZButton('Create workout', onPressed: onCreate),
        const SizedBox(height: 4),
        // Lower than a quiet ZButton, as drawn.
        ZTap(
          label: 'See ready-made workouts',
          onTap: () => unawaited(_showReadyMade(context)),
          corner: 24,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: const Center(
              heightFactor: 1,
              child: Text(
                'See ready-made workouts',
                textAlign: TextAlign.center,
                style: ZText.name,
              ),
            ),
          ),
        ),
      ],
    ),
  );

  static const _starters = [
    (StarterPlan.pushPullLegs, 'Push, pull, legs', 3),
    (StarterPlan.fullBody, 'Full body', 2),
    (StarterPlan.upperLower, 'Upper, lower', 2),
  ];

  /// The ready-made plans. A tap adds one.
  Future<void> _showReadyMade(BuildContext context) async {
    final chosen = await showZSheet<StarterPlan>(
      context,
      title: 'Ready-made workouts',
      builder: (sheet) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (plan, name, count) in _starters)
            ZRow(
              title: name,
              subtitle: '$count workouts ready to use',
              divider: plan != _starters.last.$1,
              onTap: () => Navigator.of(sheet).pop(plan),
            ),
        ],
      ),
    );
    if (chosen == null) return;
    try {
      await plans.addStarter(chosen);
    } catch (error, stackTrace) {
      const failure = "Couldn't add the workouts";
      Logger('FirstWorkoutCard').severe(failure, error, stackTrace);
      if (context.mounted) showZNote(context, failure);
    }
  }
}
