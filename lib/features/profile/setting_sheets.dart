import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../domain/appearance.dart';
import '../../domain/profile.dart';
import '../../domain/stores.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/press.dart';
import '../../ui/surfaces.dart';
import 'profile_controller.dart';

const _goalSize = 46.0;
const _restStep = 15;
const _restMax = 600;

Widget _done(BuildContext sheet) =>
    ZButton('Done', onPressed: () => Navigator.of(sheet).pop());

/// A sheet whose content follows the profile.
void _show(
  BuildContext context,
  ProfileController controller, {
  required String title,
  required Widget Function(BuildContext, Profile) builder,
  WidgetBuilder? bottom,
}) => unawaited(
  showZSheet<void>(
    context,
    title: title,
    builder: (_) => ListenableBuilder(
      listenable: controller,
      builder: (context, _) => builder(context, controller.profile),
    ),
    bottom: bottom,
  ),
);

void showGoalSheet(BuildContext context, ProfileController controller) => _show(
  context,
  controller,
  title: 'Weekly goal',
  bottom: _done,
  builder: (context, profile) => Padding(
    padding: const EdgeInsets.only(top: 8, bottom: 20),
    child: LayoutBuilder(
      builder: (context, constraints) {
        // Smaller on narrow screens, so that all seven stay in one row.
        final size = math.max(
          ZSize.touch,
          math.min(_goalSize, (constraints.maxWidth - 12) / 7),
        );
        return Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 2,
          runSpacing: 6,
          children: [
            for (var goal = 1; goal <= 7; goal++)
              _GoalCircle(
                goal,
                size: size,
                selected: goal == profile.weeklyGoal,
                onTap: () =>
                    controller.apply((p) => p.copyWith(weeklyGoal: goal)),
              ),
          ],
        );
      },
    ),
  ),
);

class _GoalCircle extends StatelessWidget {
  const _GoalCircle(
    this.goal, {
    required this.size,
    required this.selected,
    required this.onTap,
  });
  final int goal;
  final double size;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    return ZTap(
      label: '$goal',
      selected: selected,
      corner: size / 2,
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: selected ? z.selected : z.fill,
        ),
        child: Text(
          '$goal',
          style: ZText.label.copyWith(color: selected ? z.onSelected : z.ink),
        ),
      ),
    );
  }
}

void showRestSheet(BuildContext context, ProfileController controller) {
  void step(int by) => controller.apply(
    (p) => p.copyWith(restSeconds: (p.restSeconds + by).clamp(0, _restMax)),
  );
  _show(
    context,
    controller,
    title: 'Rest between sets',
    bottom: _done,
    builder: (context, profile) => Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 20),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: ZStepper(
            value: clockText(Duration(seconds: profile.restSeconds)),
            size: 56,
            lessLabel: 'Less rest',
            moreLabel: 'More rest',
            onLess: profile.restSeconds > 0 ? () => step(-_restStep) : null,
            onMore: profile.restSeconds < _restMax
                ? () => step(_restStep)
                : null,
          ),
        ),
      ),
    ),
  );
}

/// A choice closes the sheet, so it has no button.
void showUnitSheet(BuildContext context, ProfileController controller) => _show(
  context,
  controller,
  title: 'Weight unit',
  builder: (context, profile) => _Choices(
    const [(WeightUnit.kg, 'Kilograms (kg)'), (WeightUnit.lb, 'Pounds (lb)')],
    selected: profile.unit,
    onChosen: (unit) => controller.apply((p) => p.copyWith(unit: unit)),
  ),
);

/// Like the unit: a choice counts at once and closes the sheet.
void showAppearanceSheet(BuildContext context, PhoneStore phone) => unawaited(
  showZSheet<void>(
    context,
    title: 'Appearance',
    builder: (_) => _Choices(
      [
        for (final appearance in Appearance.values)
          (appearance, appearance.choice),
      ],
      selected: phone.appearance,
      onChosen: (appearance) => unawaited(phone.chooseAppearance(appearance)),
    ),
  ),
);

/// The rows of a sheet of which one is chosen. A tap closes the sheet.
class _Choices<T> extends StatelessWidget {
  const _Choices(
    this.choices, {
    required this.selected,
    required this.onChosen,
  });
  final List<(T, String)> choices;
  final T selected;
  final ValueChanged<T> onChosen;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final (value, name) in choices)
        DecoratedBox(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: context.z.line)),
          ),
          child: MergeSemantics(
            child: ZRow(
              title: name,
              kind: ZRowKind.setting,
              divider: false,
              trailing: ZRadio(selected: value == selected),
              onTap: () {
                onChosen(value);
                Navigator.of(context).pop();
              },
            ),
          ),
        ),
    ],
  );
}

/// Where the bundled exercises come from.
void showExerciseListSheet(BuildContext context) => unawaited(
  showZSheet<void>(
    context,
    title: 'Exercise list',
    builder: (_) => const Padding(
      padding: EdgeInsets.only(bottom: 20),
      child: Text('strengthlog.com/exercise-directory'),
    ),
    bottom: _done,
  ),
);
