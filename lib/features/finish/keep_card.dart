import 'package:material_ui/material_ui.dart';

import '../../domain/plan_changes.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/icons.dart';
import '../../ui/press.dart';
import '../../ui/surfaces.dart';
import 'finish_data.dart';
import 'finish_draft.dart';

/// How many changes are shown before "3 more".
const _shown = 4;

/// The second line of a change: what its switch does.
String changeLine(PlanChange change) {
  final sets = [
    if (change.sets case final count?)
      '${countText(count, 'set')} instead of ${change.was}',
    if (change.warmUps.isNotEmpty)
      countText(change.warmUps.length, 'more warm-up'),
    if (change.windDowns.isNotEmpty)
      countText(change.windDowns.length, 'more wind-down'),
  ];
  return switch (change.kind) {
    PlanChangeKind.sets => sets.join(', '),
    PlanChangeKind.added => 'Add it',
    PlanChangeKind.removed => 'Take it out',
    PlanChangeKind.switched => [
      'instead of ${change.replaced!.name}',
      ...sets,
    ].join(', '),
  };
}

/// Offers to change the plan by what was changed today. Nothing changes unless
/// its switch is turned on.
class KeepCard extends StatefulWidget {
  const KeepCard({required this.keep, required this.draft, super.key});
  final FinishKeep keep;
  final FinishDraft draft;

  @override
  State<KeepCard> createState() => _KeepCardState();
}

class _KeepCardState extends State<KeepCard> {
  @override
  Widget build(BuildContext context) {
    final changes = widget.keep.changes;
    final more = widget.draft.allChanges ? 0 : changes.length - _shown;
    final rows = more > 0 ? changes.sublist(0, _shown) : changes;
    return ZCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
      child: ValueListenableBuilder(
        valueListenable: widget.draft.kept,
        builder: (context, kept, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ZSectionTitle('Change ${widget.keep.name} too?'),
            Padding(
              padding: const EdgeInsets.fromLTRB(2, 0, 2, 6),
              child: Text(
                'What is on counts from now on.',
                style: ZText.small.copyWith(color: context.z.inkSoft),
              ),
            ),
            for (final (index, change) in rows.indexed)
              _row(
                change,
                on: kept.contains(change.key),
                divider: more > 0 || index < rows.length - 1,
              ),
            if (more > 0) _more(more),
          ],
        ),
      ),
    );
  }

  void _toggle(PlanChange change, bool on) {
    final kept = widget.draft.kept;
    kept.value = on
        ? {...kept.value, change.key}
        : ({...kept.value}..remove(change.key));
  }

  /// The whole row is the switch (CH3).
  Widget _row(PlanChange change, {required bool on, required bool divider}) {
    final line = changeLine(change);
    final label = '${change.exercise.name}, $line, change ${widget.keep.name}';
    return ZTap(
      key: ValueKey(change.key),
      label: label,
      toggled: on,
      corner: ZSize.iconCorner,
      onTap: () => _toggle(change, !on),
      child: ZRow(
        title: change.exercise.name,
        subtitle: line,
        leading: EquipmentIcon(change.exercise.equipment),
        trailing: ExcludeFocus(
          child: ZSwitch(
            label: label,
            value: on,
            onChanged: (value) => _toggle(change, value),
          ),
        ),
        divider: divider,
      ),
    );
  }

  Widget _more(int count) => ZTap(
    label: '$count more',
    corner: ZSize.iconCorner,
    onTap: () => setState(() => widget.draft.allChanges = true),
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 52),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Row(
          spacing: 8,
          children: [
            Expanded(child: Text('$count more', style: ZText.name)),
            const ZGlyph(ZIcon.down, size: 20),
          ],
        ),
      ),
    ),
  );
}
