import 'package:material_ui/material_ui.dart';

import '../../domain/cover.dart';
import '../../domain/cover_spec.dart';
import '../../domain/plan.dart';
import '../../domain/profile.dart';
import '../../domain/set_start.dart';
import '../../domain/wording.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/cover.dart';
import '../../ui/press.dart';
import '../../ui/surfaces.dart';
import '../../ui/text_scale.dart';
import 'card_texts.dart';
import 'carriable.dart';
import 'carry.dart';
import 'carry_steps.dart';
import 'pile.dart';
import 'slip.dart';
import 'workouts_selection.dart';

/// What every card of the page needs to draw itself and to be used.
typedef CardContext = ({
  WorkoutsSelection selection,
  WeightUnit unit,
  NextSets next,
  DateTime today,
  ValueChanged<WorkoutPlan> onStart,
  ValueChanged<WorkoutPlan> onEdit,

  /// Null for a card that cannot be carried.
  Carry? carry,
});

/// One workout of the stack: cover, name and day, and when open its exercises
/// with "Start workout" and "Edit".
class WorkoutCard extends StatelessWidget {
  const WorkoutCard({
    required this.plan,
    required this.cards,
    this.tail = ZSize.cardCorner,
    this.foot = 44,
    this.reveal,
    this.uncovered = false,
    super.key,
  });
  final WorkoutPlan plan;
  final CardContext cards;

  /// Room below the name of a closed card, which the next one covers.
  final double tail;

  /// Room below the buttons of an open card.
  final double foot;

  /// Set for a card in a folder, which only shows its upper edge at 0.
  final Animation<double>? reveal;

  /// A card in a folder with room below it, where nothing hides its lower edge.
  final bool uncovered;

  @override
  Widget build(BuildContext context) {
    final look = context.art.covers.looks[plan.color.index];
    final content = SelectionBuilder<bool>(
      selection: cards.selection,
      select: () => cards.selection.openPlan == plan.id,
      builder: (context, open) => _Content(this, open),
    );
    const round = Radius.circular(ZSize.cardCorner);
    final corners = reveal == null || uncovered
        ? const BorderRadius.all(round)
        : const BorderRadius.vertical(top: round);
    return RepaintBoundary(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: look.background,
          // The steel of the theme keeps its angle on any card.
          gradient: plan.color == CoverColor.steel
              ? look.gradientLike(context.z.steel)
              : look.gradient,
          borderRadius: corners,
          boxShadow: context.art.shadows.stackedCard,
        ),
        child: CustomPaint(
          foregroundPainter: ZTopLight(context.art.shadows.cardEdge),
          child: DefaultTextStyle.merge(
            style: ZText.body.copyWith(color: look.ink),
            child: switch (reveal) {
              null => content,
              final reveal => Slip(reveal: reveal, child: content),
            },
          ),
        ),
      ),
    );
  }
}

class _Content extends StatefulWidget {
  const _Content(this.card, this.open);
  final WorkoutCard card;
  final bool open;

  @override
  State<_Content> createState() => _ContentState();
}

class _ContentState extends State<_Content> {
  /// Only a card the user opens fades its exercises in.
  var _opened = false;

  @override
  void didUpdateWidget(_Content old) {
    super.didUpdateWidget(old);
    if (widget.open != old.open) _opened = widget.open;
  }

  @override
  Widget build(BuildContext context) {
    final card = widget.card;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Head(card, widget.open),
        if (!widget.open)
          SizedBox(height: card.tail)
        else
          TweenAnimationBuilder<double>(
            tween: Tween(begin: _opened ? 0 : 1, end: 1),
            duration: ZMotion.calm(context) ? Duration.zero : ZMotion.sheet,
            curve: Curves.easeOut,
            builder: (context, shown, child) => Opacity(
              opacity: shown,
              child: Transform.translate(
                offset: Offset(0, -8 * (1 - shown)),
                child: child,
              ),
            ),
            child: _Body(card),
          ),
      ],
    );
  }
}

/// The part that is always there. It opens and closes the card.
class _Head extends StatelessWidget {
  const _Head(this.card, this.open);
  final WorkoutCard card;
  final bool open;

  @override
  Widget build(BuildContext context) {
    final plan = card.plan;
    final sub = context.art.covers.looks[plan.color.index].sub;
    final day = plan.lastDone == null
        ? null
        : dayText(plan.lastDone!, card.cards.today);
    final stacked = hasLargeText(context);
    final name = Text(
      plan.name,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: ZText.heading,
    );
    final date = day == null
        ? null
        : Text(day, style: ZText.small.copyWith(color: sub));
    final carry = card.cards.carry;
    final head = Semantics(
      expanded: open,
      child: ZTap(
        label: day == null ? plan.name : '${plan.name}, $day',
        onTap: () {
          if (!open) PileColumn.reveal(context);
          card.cards.selection.togglePlan(plan.id);
        },
        corner: ZSize.cardCorner,
        onDark: plan.color == CoverColor.night,
        actions: carry == null ? null : planSteps(carry, plan.id),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 76),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 20, 14),
            child: Row(
              children: [
                RepaintBoundary(
                  child: WorkoutCover(
                    plan.cover,
                    size: ZSize.coverInRow,
                    ring: true,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: stacked
                      ? Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [name, ?date],
                        )
                      : name,
                ),
                if (!stacked && date != null) ...[
                  const SizedBox(width: 12),
                  date,
                ],
              ],
            ),
          ),
        ),
      ),
    );
    if (carry == null) return head;
    return Carriable(
      carry: carry,
      id: plan.id,
      onPick: (context, at) =>
          carry.pickPlan(plan.id, context, at, (_) => _carried(carry)),
      child: head,
    );
  }

  /// The card as it is carried: closed, and by itself.
  Widget _carried(Carry carry) => CarriedCard(
    carry: carry,
    child: _Lifted(
      child: WorkoutCard(
        plan: card.plan,
        cards: carriedCards(card.cards),
        tail: 0,
      ),
    ),
  );
}

/// The shadow of what is lifted.
class _Lifted extends StatelessWidget {
  const _Lifted({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: const BorderRadius.all(Radius.circular(ZSize.cardCorner)),
      boxShadow: context.art.shadows.liftedRow,
    ),
    child: child,
  );
}

/// [cards] for one that is carried: closed and without any use.
CardContext carriedCards(CardContext cards) => (
  selection: WorkoutsSelection()..settle(),
  unit: cards.unit,
  next: cards.next,
  today: cards.today,
  onStart: (_) {},
  onEdit: (_) {},
  carry: null,
);

/// The exercises and the two buttons.
class _Body extends StatelessWidget {
  const _Body(this.card);
  final WorkoutCard card;

  @override
  Widget build(BuildContext context) {
    final plan = card.plan;
    final look = context.art.covers.looks[plan.color.index];
    final orange = plan.color == CoverColor.orange;
    final start = ZButton(
      'Start workout',
      onColor: true,
      onOrange: orange,
      onPressed: () => card.cards.onStart(plan),
    );
    final edit = ZButton(
      'Edit',
      kind: ZButtonKind.second,
      onColor: true,
      onOrange: orange,
      onPressed: () => card.cards.onEdit(plan),
    );
    return Padding(
      padding: EdgeInsets.only(bottom: card.foot),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final planned in plan.exercises)
                  _ExerciseLine(
                    planned,
                    card.cards.next(plan.id, planned),
                    card.cards.unit,
                    look,
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
            child: hasLargeText(context)
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 8,
                    children: [start, edit],
                  )
                : Row(
                    spacing: 8,
                    children: [
                      Expanded(child: start),
                      SizedBox(width: 96, child: edit),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

/// 45 high with its divider. From 130% text on, and for a long list of reps,
/// the values go below the name.
class _ExerciseLine extends StatelessWidget {
  const _ExerciseLine(this.planned, this.next, this.unit, this.look);
  final PlannedExercise planned;

  /// Its sets with the weight of next time.
  final List<SetEntry> next;
  final WeightUnit unit;
  final CoverLook look;

  static const _figures = [FontFeature.tabularFigures()];

  /// Longer than this, the reps of each set leave the name no room beside them.
  static const _beside = 20;

  @override
  Widget build(BuildContext context) {
    final (:sets, :weight) = exerciseColumns(
      next,
      unit,
      topReps: planned.range,
    );
    final stacked = hasLargeText(context) || sets.length > _beside;
    final name = Text(
      planned.exercise.name,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: ZText.name,
    );
    final count = Text(
      sets,
      style: ZText.small.copyWith(color: look.sub, fontFeatures: _figures),
    );
    final load = Text(
      weight,
      textAlign: TextAlign.right,
      style: ZText.label.copyWith(fontFeatures: _figures),
    );
    return MergeSemantics(
      child: Container(
        constraints: const BoxConstraints(minHeight: 45),
        padding: EdgeInsets.symmetric(vertical: stacked ? 8 : 0),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: look.line)),
        ),
        child: stacked
            ? Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  name,
                  Wrap(spacing: 12, children: [count, load]),
                ],
              )
            : Row(
                children: [
                  Expanded(child: name),
                  const SizedBox(width: 8),
                  count,
                  ConstrainedBox(
                    constraints: const BoxConstraints(minWidth: 78),
                    child: Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: load,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
