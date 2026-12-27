import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../domain/plan.dart';
import '../../domain/wording.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/icons.dart';
import '../../ui/press.dart';
import '../../ui/surfaces.dart';
import 'carriable.dart';
import 'carry.dart';
import 'carry_steps.dart';
import 'pile.dart';
import 'slip.dart';
import 'workout_card.dart';
import 'workouts_selection.dart';

/// How much narrower each card behind is.
const _narrower = 5.0;

/// A folder: a pocket with the upper edges of its workouts, which open in
/// place above it.
class FolderStack extends StatefulWidget {
  const FolderStack({
    required this.folder,
    required this.plans,
    required this.cards,
    required this.onEdit,
    this.hint = false,
    this.lifted = false,
    super.key,
  });
  final PlanFolder folder;
  final List<WorkoutPlan> plans;
  final CardContext cards;
  final VoidCallback onEdit;

  /// Whether it says how to fill it when it is empty and open.
  final bool hint;

  /// It is the one under the finger, with the shadow of that.
  final bool lifted;

  @override
  State<FolderStack> createState() => _FolderStackState();
}

class _FolderStackState extends State<FolderStack>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motion = AnimationController(
    vsync: this,
    duration: ZMotion.folder,
    value: _open ? 1 : 0,
  )..addStatusListener(_settled);
  late final _reveal = CurvedAnimation(parent: _motion, curve: ZMotion.settle);

  WorkoutsSelection get _selection => widget.cards.selection;
  bool get _open =>
      widget.cards.carry?.isOpen(widget.folder.id) ??
      _selection.openFolder == widget.folder.id;

  late bool _wasOpen;

  @override
  void initState() {
    super.initState();
    _wasOpen = _open;
    _selection.addListener(_follow);
  }

  @override
  void didUpdateWidget(FolderStack old) {
    super.didUpdateWidget(old);
    _turnTo();
  }

  /// A card that opens elsewhere leaves the folder as it is.
  void _follow() {
    if (_open == _wasOpen) return;
    _turnTo();
    setState(() {});
  }

  void _turnTo() {
    if (_open == _wasOpen) return;
    _wasOpen = _open;
    final target = _open ? 1.0 : 0.0;
    if (ZMotion.calm(context)) {
      _motion.value = target;
    } else {
      _motion.animateTo(target);
    }
  }

  /// A closed folder drops the cards that do not peek out.
  void _settled(AnimationStatus status) {
    if (status.isCompleted) widget.cards.carry?.aimAgain();
    setState(() {});
  }

  @override
  void dispose() {
    _selection.removeListener(_follow);
    _reveal.dispose();
    _motion.dispose();
    super.dispose();
  }

  /// Open, it always holds the room of a carried workout, at its end when that
  /// is somewhere else.
  PileSlot? _slot(List<WorkoutPlan> shown) {
    final carry = widget.cards.carry;
    final held = carry?.held;
    if (held == null || held.isFolder || !_open) return null;
    return (
      index: carry!.childAt([
        for (final plan in shown) plan.id,
      ], folder: widget.folder.id),
      lead: -ZSize.cardCorner,
      height: held.size.height + ZSize.cardCorner,
    );
  }

  /// The folder as it is carried: closed, and by itself.
  Widget _carried(Carry carry) => CarriedCard(
    carry: carry,
    child: FolderStack(
      folder: widget.folder,
      plans: widget.plans,
      cards: carriedCards(widget.cards),
      onEdit: () {},
      lifted: true,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final plans = widget.plans;
    final peeks = math.min(plans.length, Slip.peeks);
    final closed = !_open && _motion.value == 0;
    final shown = closed ? plans.sublist(plans.length - peeks) : plans;
    final carry = widget.cards.carry;
    final held = shown.indexWhere((plan) => plan.id == carry?.held?.id);
    final slot = _slot(shown);
    final above = slot == null
        ? -1
        : slot.index - (slot.index - 1 == held ? 2 : 1);
    return PileColumn(
      key: carry?.inside(widget.folder.id),
      turn: carry?.turn ?? 0,
      hidden: held < 0 ? null : held,
      slot: slot,
      // One for each card and one for the pocket.
      leads: List.filled(shown.length + 1, -ZSize.cardCorner),
      children: [
        for (var i = 0; i < shown.length; i++)
          _Inset(
            key: ValueKey(shown[i].id),
            reveal: _reveal,
            // Counted from the back, the last card is the widest.
            side: math.min(shown.length - i, peeks) * _narrower,
            child: WorkoutCard(
              plan: shown[i],
              cards: widget.cards,
              reveal: _reveal,
              uncovered: i == above,
            ),
          ),
        _Pocket(
          key: const ValueKey('pocket'),
          folder: widget.folder,
          count: plans.length - (held < 0 ? 0 : 1),
          aimed: carry?.aimsAt(widget.folder.id) ?? false,
          hint: widget.hint && carry?.held == null,
          lifted: widget.lifted,
          carriable: (pocket) => carry == null
              ? pocket
              : Carriable(
                  id: widget.folder.id,
                  carry: carry,
                  onPick: (context, at) => carry.pickFolder(
                    widget.folder.id,
                    context,
                    at,
                    (_) => _carried(carry),
                  ),
                  child: pocket,
                ),
          actions: carry == null ? null : folderSteps(carry, widget.folder.id),
          open: _open,
          reveal: _reveal,
          onTap: () => _selection.toggleFolder(widget.folder.id),
          onEdit: widget.onEdit,
          onCreate: () =>
              unawaited(Routes.plan(context, null, folderId: widget.folder.id)),
        ),
      ],
    );
  }
}

/// Keeps a closed card narrower than the pocket.
class _Inset extends StatelessWidget {
  const _Inset({
    required this.reveal,
    required this.side,
    required this.child,
    super.key,
  });
  final Animation<double> reveal;
  final double side;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: reveal,
    child: child,
    builder: (context, child) => Padding(
      padding: EdgeInsets.symmetric(horizontal: side * (1 - reveal.value)),
      child: child,
    ),
  );
}

/// 72 high: name and number of workouts, and when open the buttons for a new
/// workout inside and for the folder.
class _Pocket extends StatelessWidget {
  const _Pocket({
    required this.folder,
    required this.count,
    required this.open,
    required this.reveal,
    required this.onTap,
    required this.onEdit,
    required this.onCreate,
    required this.carriable,
    required this.actions,
    required this.aimed,
    required this.hint,
    required this.lifted,
    super.key,
  });
  final PlanFolder folder;
  final int count;

  /// Makes it one that can be carried.
  final Widget Function(Widget pocket) carriable;
  final Map<CustomSemanticsAction, VoidCallback>? actions;

  /// What is carried would go into it.
  final bool aimed;
  final bool hint;
  final bool lifted;
  final bool open;
  final Animation<double> reveal;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    final counted = count == 0 ? 'Empty' : countText(count, 'workout');
    final chevron = RotationTransition(
      turns: Tween<double>(begin: 0, end: 0.5).animate(reveal),
      child: const ZGlyph(ZIcon.down, size: 22),
    );
    final name = ZTap(
      label: '${folder.name}, $counted',
      onTap: onTap,
      corner: ZSize.cardCorner,
      actions: actions,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 12, open ? 0 : 18, 12),
        child: Row(
          children: [
            const ZGlyph(ZIcon.folder, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Wrap(
                spacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    folder.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: ZText.label,
                  ),
                  Text(
                    count == 0 && hint && open
                        ? 'Hold a workout to move it here'
                        : counted,
                    style: ZText.small.copyWith(color: z.onFolderSoft),
                  ),
                ],
              ),
            ),
            if (!open) chevron,
          ],
        ),
      ),
    );
    final pocket = RepaintBoundary(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: z.folder,
          borderRadius: const BorderRadius.all(
            Radius.circular(ZSize.cardCorner),
          ),
          boxShadow: lifted
              ? context.art.shadows.liftedRow
              : context.art.shadows.folderPocket,
        ),
        child: CustomPaint(
          foregroundPainter: aimed
              ? _AimedRing(z.accent)
              : ZTopLight(context.art.shadows.folderEdge),
          child: DefaultTextStyle.merge(
            style: ZText.body.copyWith(color: z.ink),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 72),
              child: Row(
                children: [
                  Expanded(
                    child: Semantics(expanded: open, child: name),
                  ),
                  if (open) ...[
                    ZTap(
                      label: 'New workout in ${folder.name}',
                      onTap: onCreate,
                      corner: ZSize.headerButton / 2,
                      child: const SizedBox.square(
                        dimension: ZSize.headerButton,
                        child: Center(child: ZGlyph(ZIcon.add, stroke: 2.4)),
                      ),
                    ),
                    ZTap(
                      label: 'Edit folder ${folder.name}',
                      onTap: onEdit,
                      corner: ZSize.headerButton / 2,
                      child: const SizedBox.square(
                        dimension: ZSize.headerButton,
                        child: Center(child: ZGlyph(ZIcon.moreHorizontal)),
                      ),
                    ),
                    ZTap(
                      label: 'Close ${folder.name}',
                      onTap: onTap,
                      corner: ZSize.headerButton / 2,
                      child: SizedBox.square(
                        dimension: ZSize.headerButton,
                        child: Center(child: chevron),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
    // The mouth of the folder opens a little.
    return carriable(
      AnimatedSlide(
        offset: Offset(0, aimed && !open ? 0.08 : 0),
        duration: ZMotion.calm(context) ? Duration.zero : ZMotion.press,
        child: pocket,
      ),
    );
  }
}

/// The outline of a folder that what is carried would go into.
class _AimedRing extends CustomPainter {
  const _AimedRing(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawRRect(
    RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(ZSize.cardCorner),
    ).deflate(1.5),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = color,
  );

  @override
  bool shouldRepaint(_AimedRing old) => color != old.color;
}
