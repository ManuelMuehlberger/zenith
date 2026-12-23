import 'dart:async';

import 'package:logging/logging.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/plan.dart';
import '../../domain/stores.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/press.dart';
import '../../ui/surfaces.dart';

/// Takes the place of the deck while there is no workout to start.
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
        _Quiet(
          'See ready-made workouts',
          onTap: () => unawaited(showReadyMade(context, plans)),
        ),
      ],
    ),
  );
}

/// The quiet button of this card, lower than `ZButton`.
class _Quiet extends StatelessWidget {
  const _Quiet(this.label, {required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ZTap(
    label: label,
    onTap: onTap,
    corner: 24,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Center(
        heightFactor: 1,
        child: Text(label, textAlign: TextAlign.center, style: ZText.name),
      ),
    ),
  );
}

const _starters = [
  (StarterPlan.pushPullLegs, 'Push, pull, legs', 3),
  (StarterPlan.fullBody, 'Full body', 2),
  (StarterPlan.upperLower, 'Upper, lower', 2),
];

/// The ready-made plans. A tap adds one.
Future<void> showReadyMade(BuildContext context, PlanStore plans) async {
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
    Logger('Home').severe("Couldn't add the workouts", error, stackTrace);
    if (context.mounted) showZNote(context, "Couldn't add the workouts");
  }
}
