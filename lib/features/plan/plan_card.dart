import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/cover.dart';
import '../../domain/cover_spec.dart';
import '../../domain/plan.dart';
import '../../domain/wording.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/cover.dart';
import '../../ui/icons.dart';
import '../../ui/press.dart';
import '../../ui/text_scale.dart';
import 'plan_controller.dart';

/// Above this length a name is set smaller, so that it takes fewer lines.
const _shortName = 18;

/// How much of the text colour the empty name field shows.
const _hintStrength = 0.75;

/// The first card, in the colour of the cover: name, size of the workout,
/// cover and the main button.
class PlanCard extends StatelessWidget {
  const PlanCard({
    required this.controller,
    required this.onCover,
    required this.onStart,
    required this.onAdd,
    super.key,
  });
  final PlanController controller;
  final VoidCallback onCover;
  final VoidCallback onStart;
  final VoidCallback onAdd;

  static String _meta(WorkoutPlan plan) {
    if (plan.exercises.isEmpty) return 'No exercises yet';
    final sets = plan.exercises.fold(
      0,
      (sum, e) => sum + countedSets(e.sets).length,
    );
    return '${countText(plan.exercises.length, 'exercise')}, '
        '${countText(sets, 'set')}\nAbout ${plannedMinutes(plan)} min';
  }

  @override
  Widget build(BuildContext context) {
    final plan = controller.plan;
    final look = context.art.covers.looks[plan.color.index];
    final dark = plan.color == CoverColor.night;
    // From 130% text on, the cover stands above the name (TY7).
    final stacked = hasLargeText(context);
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        _NameField(
          controller.nameField,
          focusNode: controller.nameFocus,
          ink: look.ink,
          line: look.line,
        ),
        Text(_meta(plan), style: ZText.small.copyWith(color: look.sub)),
      ],
    );
    final cover = _CoverButton(plan, onTap: onCover, onDark: dark);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        color: look.background,
        // The steel of the theme keeps its angle on any card.
        gradient: plan.color == CoverColor.steel
            ? look.gradientLike(context.z.steel)
            : look.gradient,
        borderRadius: const BorderRadius.all(Radius.circular(ZSize.cardCorner)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 18, 0),
            child: stacked
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 12,
                    children: [
                      Align(alignment: Alignment.centerRight, child: cover),
                      text,
                    ],
                  )
                : Row(
                    spacing: 16,
                    children: [
                      Expanded(child: text),
                      cover,
                    ],
                  ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 18, 14, 0),
            child: ZButton(
              plan.exercises.isEmpty ? 'Add exercises' : 'Start workout',
              // Beside "Save workout" of a new one, starting steps back.
              kind: controller.isNew && plan.exercises.isNotEmpty
                  ? ZButtonKind.second
                  : ZButtonKind.main,
              onColor: true,
              onOrange: plan.color == CoverColor.orange,
              onDark: dark,
              onPressed: plan.exercises.isEmpty ? onAdd : onStart,
            ),
          ),
        ],
      ),
    );
  }
}

/// The name, typed where it is shown, on a line in the colour of the card.
class _NameField extends StatelessWidget {
  const _NameField(
    this.controller, {
    required this.focusNode,
    required this.ink,
    required this.line,
  });
  final TextEditingController controller;
  final FocusNode focusNode;
  final Color ink;
  final Color line;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final role = controller.text.length > _shortName
          ? ZText.heading
          : ZText.title;
      final style = role.copyWith(color: ink, height: 1.12);
      final border = UnderlineInputBorder(
        borderSide: BorderSide(color: line),
        borderRadius: BorderRadius.zero,
      );
      // A large title grows less (TY6).
      return MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.3,
        child: MergeSemantics(
          child: Semantics(
            label: 'Workout name',
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              maxLines: null,
              keyboardType: TextInputType.text,
              textInputAction: TextInputAction.done,
              textCapitalization: TextCapitalization.sentences,
              inputFormatters: [
                FilteringTextInputFormatter.singleLineFormatter,
              ],
              style: style,
              cursorColor: ink,
              decoration: InputDecoration(
                hint: ExcludeSemantics(
                  child: Text(
                    'Name it',
                    style: style.copyWith(
                      color: ink.withValues(alpha: _hintStrength),
                    ),
                  ),
                ),
                isDense: true,
                filled: false,
                visualDensity: VisualDensity.standard,
                constraints: const BoxConstraints(minHeight: ZSize.touch),
                // The last one of them is the line.
                contentPadding: const EdgeInsets.only(top: 5, bottom: 8),
                border: border,
                enabledBorder: border,
                focusedBorder: border,
              ),
            ),
          ),
        ),
      );
    },
  );
}

/// The cover with a pencil on its corner.
class _CoverButton extends StatelessWidget {
  const _CoverButton(this.plan, {required this.onTap, required this.onDark});
  final WorkoutPlan plan;
  final VoidCallback onTap;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    return ZTap(
      label: plan.coverImage == null
          ? 'Change cover, now ${styleName(plan.style)}'
          : 'Change cover, now your own picture',
      corner: 20,
      onDark: onDark,
      onTap: onTap,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          WorkoutCover(plan.cover, size: ZSize.coverOnPlan),
          Positioned(
            right: -8,
            bottom: -8,
            child: Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: z.paper,
                boxShadow: context.art.shadows.coverButton,
              ),
              child: ZGlyph(ZIcon.edit, size: 20, color: z.onPaper),
            ),
          ),
        ],
      ),
    );
  }
}
