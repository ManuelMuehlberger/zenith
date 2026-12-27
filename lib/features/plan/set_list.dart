import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../domain/set_kind.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/icons.dart';
import '../../ui/press.dart';
import '../../ui/unfold.dart';

/// One set of the list: what its row says, and what shows when it is open.
typedef SetRow = ({
  SetKind kind,

  /// The one it has as a normal set, for its circle.
  int number,

  /// `Set 3` or `Warm-up`.
  String name,

  /// `60 kg × 8`.
  String amount,
  Widget fields,
  ValueChanged<SetKind> onKind,

  /// Null for the only set, which stays.
  VoidCallback? onRemove,
});

/// The sets of an exercise, short to read. A tap opens the one at [open] in
/// place, with its fields and kinds. Below them "Add a set", which a null
/// [onAdd] disables. The sheet around it scrolls.
// policy: allow-public-api "Each set" of the exercise sheet
class SetList extends StatelessWidget {
  const SetList(
    this.sets, {
    required this.open,
    required this.onToggle,
    this.onAdd,
    super.key,
  });
  final List<SetRow> sets;

  /// Null while all are closed.
  final int? open;
  final ValueChanged<int> onToggle;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    final line = BoxDecoration(
      border: Border(top: BorderSide(color: context.z.line)),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          decoration: line,
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, set) in sets.indexed)
                _Set(set, open: i == open, onToggle: () => onToggle(i)),
            ],
          ),
        ),
        Container(decoration: line, child: _add(context)),
      ],
    );
  }

  Widget _add(BuildContext context) {
    final color = onAdd == null ? context.z.inkSoft : context.z.ink;
    return ZTap(
      label: 'Add a set',
      corner: ZSize.iconCorner,
      onTap: onAdd,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Row(
          spacing: 8,
          children: [
            SizedBox.square(
              dimension: ZSize.touch,
              child: Center(child: ZGlyph(ZIcon.add, size: 20, color: color)),
            ),
            Flexible(
              child: Text(
                'Add a set',
                style: ZText.name.copyWith(color: color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The row of one set, and below it what opens in place.
class _Set extends StatefulWidget {
  const _Set(this.set, {required this.open, required this.onToggle});
  final SetRow set;
  final bool open;
  final VoidCallback onToggle;

  @override
  State<_Set> createState() => _SetState();
}

class _SetState extends State<_Set> {
  Timer? _reveal;

  @override
  void initState() {
    super.initState();
    // Open from the start, such as when the sheet comes back.
    if (widget.open) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _show());
    }
  }

  @override
  void didUpdateWidget(_Set old) {
    super.didUpdateWidget(old);
    if (old.open == widget.open) return;
    _reveal?.cancel();
    if (!widget.open) return;
    _reveal = Timer(
      ZMotion.calm(context) ? Duration.zero : ZMotion.fold,
      _show,
    );
  }

  @override
  void dispose() {
    _reveal?.cancel();
    super.dispose();
  }

  /// Scrolls the sheet until all of it is seen, its row first where it does
  /// not fit.
  Future<void> _show() async {
    for (final policy in const [
      ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      ScrollPositionAlignmentPolicy.keepVisibleAtStart,
    ]) {
      if (!mounted) return;
      await Scrollable.ensureVisible(
        context,
        duration: ZMotion.calm(context) ? Duration.zero : ZMotion.fold,
        curve: Curves.easeOut,
        alignmentPolicy: policy,
      );
    }
  }

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _row(context),
        ZUnfold(open: widget.open, child: _opened(context)),
      ],
    ),
  );

  Widget _row(BuildContext context) {
    final z = context.z;
    final set = widget.set;
    final normal = set.kind == SetKind.normal;
    return ZTap(
      label: '${set.name}, ${set.amount}',
      expanded: widget.open,
      corner: ZSize.iconCorner,
      onTap: widget.onToggle,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Row(
          children: [
            SizedBox.square(
              dimension: ZSize.touch,
              child: Center(
                child: ZSetCircle(
                  kind: set.kind,
                  number: set.number,
                  ink: normal ? z.inkSoft : z.onAccent,
                  fill: normal ? null : z.accent,
                  ring: normal ? z.dashed : null,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(child: _amount(context)),
            AnimatedRotation(
              turns: widget.open ? 0.5 : 0,
              duration: ZMotion.calm(context) ? Duration.zero : ZMotion.fold,
              child: ZGlyph(ZIcon.down, size: 20, color: z.ink),
            ),
            const SizedBox(width: 8),
          ],
        ),
      ),
    );
  }

  Widget _amount(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Wrap(
      spacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          widget.set.amount,
          style: ZText.name.copyWith(
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        if (widget.set.kind != SetKind.normal)
          Text(
            widget.set.kind.label,
            style: ZText.small.copyWith(color: context.z.inkSoft),
          ),
      ],
    ),
  );

  Widget _opened(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 4),
    padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
    decoration: BoxDecoration(
      color: context.z.fill,
      borderRadius: const BorderRadius.all(Radius.circular(ZSize.cardCorner)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 4,
      children: [
        widget.set.fields,
        ZSetKinds(
          kind: widget.set.kind,
          name: widget.set.name,
          onChanged: widget.set.onKind,
          onRemove: widget.set.onRemove,
        ),
      ],
    ),
  );
}
