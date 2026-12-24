import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../domain/plan.dart';
import '../../domain/wording.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/icons.dart';
import '../../ui/press.dart';
import '../../ui/surfaces.dart';
import 'pile.dart';
import 'workout_card.dart';
import 'workouts_selection.dart';

/// How many cards peek out of a closed folder, so that a full one stays small.
const _peeks = 4;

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
    super.key,
  });
  final PlanFolder folder;
  final List<WorkoutPlan> plans;
  final CardContext cards;
  final VoidCallback onEdit;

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
  bool get _open => _selection.openFolder == widget.folder.id;

  late bool _wasOpen;

  @override
  void initState() {
    super.initState();
    _wasOpen = _open;
    _selection.addListener(_follow);
  }

  /// A card that opens elsewhere leaves the folder as it is.
  void _follow() {
    if (_open == _wasOpen) return;
    _wasOpen = _open;
    final target = _open ? 1.0 : 0.0;
    if (ZMotion.calm(context)) {
      _motion.value = target;
    } else {
      _motion.animateTo(target);
    }
    setState(() {});
  }

  /// A closed folder drops the cards that do not peek out.
  void _settled(AnimationStatus status) => setState(() {});

  @override
  void dispose() {
    _selection.removeListener(_follow);
    _reveal.dispose();
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final plans = widget.plans;
    final peeks = math.min(plans.length, _peeks);
    final closed = !_open && _motion.value == 0;
    final shown = closed ? plans.sublist(plans.length - peeks) : plans;
    return PileColumn(
      leads: [
        for (var i = 0; i < shown.length; i++) i == 0 ? 0 : -ZSize.cardCorner,
        shown.isEmpty ? 0 : -ZSize.cardCorner,
      ],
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
            ),
          ),
        _Pocket(
          key: const ValueKey('pocket'),
          folder: widget.folder,
          count: plans.length,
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
    super.key,
  });
  final PlanFolder folder;
  final int count;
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
                    counted,
                    style: ZText.small.copyWith(color: z.onPeachSoft),
                  ),
                ],
              ),
            ),
            if (!open) chevron,
          ],
        ),
      ),
    );
    return RepaintBoundary(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: z.folder,
          borderRadius: const BorderRadius.all(
            Radius.circular(ZSize.cardCorner),
          ),
          boxShadow: ZShadows.folderPocket,
        ),
        child: CustomPaint(
          foregroundPainter: ZTopLight(z.card.withValues(alpha: 0.7)),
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
                        child: Center(
                          child: ZGlyph(ZIcon.moreHorizontal, stroke: 3.4),
                        ),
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
  }
}
