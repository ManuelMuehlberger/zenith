/// The white cards below the picture: what changed, the groups and the
/// workouts of what is picked.
library;

import 'package:material_ui/material_ui.dart';

import '../../domain/mood.dart';
import '../../domain/mood_changes.dart';
import '../../domain/mood_groups.dart';
import '../../domain/mood_wording.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/icons.dart';
import '../../ui/mood_mouths.dart';
import '../../ui/press.dart';
import '../../ui/surfaces.dart';
import '../../ui/text_scale.dart';

const _inset = 12.0;

/// A row with its mouth, a line above it unless it is the [first].
class _MoodRow extends StatelessWidget {
  const _MoodRow({
    required this.dot,
    required this.title,
    required this.note,
    required this.label,
    required this.first,
    required this.onTap,
    this.value,
  });
  final Widget dot;
  final String title;
  final String note;
  final String label;
  final String? value;
  final bool first;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    return ZTap(
      label: label,
      corner: ZSize.fieldCorner,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: _inset),
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: first ? null : Border(top: BorderSide(color: z.line)),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 60),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                spacing: 12,
                children: [
                  dot,
                  Expanded(child: _words(context)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// With large text the value moves below the name (TY7).
  Widget _words(BuildContext context) {
    final large = hasLargeText(context);
    final names = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: ZText.name),
        Text(note, style: ZText.tiny.copyWith(color: context.z.inkSoft)),
        if (large && value != null) Text(value!, style: ZText.smallStrong),
      ],
    );
    if (large || value == null) return names;
    return Row(
      spacing: 8,
      children: [
        Expanded(child: names),
        Text(value!, style: ZText.smallStrong),
      ],
    );
  }
}

class MoodChangesCard extends StatelessWidget {
  const MoodChangesCard({
    required this.changes,
    required this.unit,
    required this.today,
    required this.onTap,
    super.key,
  });
  final List<MoodChange> changes;
  final MoodUnit unit;
  final DateTime today;
  final ValueChanged<MoodChange> onTap;

  @override
  Widget build(BuildContext context) => ZCard(
    padding: const EdgeInsets.fromLTRB(6, 14, 6, 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(_inset, 0, _inset, 6),
          child: Text('What changed', style: ZText.label),
        ),
        for (final (index, change) in changes.indexed) _row(index, change),
      ],
    ),
  );

  Widget _row(int index, MoodChange change) {
    final title = moodChangeTitle(change);
    final when = moodChangeText(change, unit, today);
    return _MoodRow(
      first: index == 0,
      title: title,
      note: when,
      label: '$title, $when',
      onTap: () => onTap(change),
      dot: MouthDot(
        tilt: change.dark ? -0.95 : 0.95,
        color: MoodPalette.mouths[change.dark ? 1 : 4],
      ),
    );
  }
}

/// The workouts of what is picked, newest first. A tap opens one.
class MoodWorkoutsCard extends StatelessWidget {
  const MoodWorkoutsCard({
    required this.workouts,
    required this.today,
    required this.onTap,
    super.key,
  });

  /// Newest first.
  final List<MoodEntry> workouts;
  final DateTime today;
  final ValueChanged<MoodEntry> onTap;

  @override
  Widget build(BuildContext context) => ZCard(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, entry) in workouts.indexed) _row(index, entry),
      ],
    ),
  );

  Widget _row(int index, MoodEntry entry) {
    final when = moodDay(entry.day, today);
    final word = moodWord(entry.mood);
    return _MoodRow(
      first: index == 0,
      title: entry.name,
      note: when,
      value: word,
      label: '${entry.name}, $when, $word',
      onTap: () => onTap(entry),
      dot: MouthDot(
        tilt: MouthGlyph.tiltOf(entry.mood),
        color: MoodPalette.mouths[entry.mood - 1],
      ),
    );
  }
}

/// A mouth for each weekday or time of day, bent against the usual.
class MoodGroupCard extends StatelessWidget {
  const MoodGroupCard(this.group, {super.key});
  final MoodGroup group;

  @override
  Widget build(BuildContext context) => ZCard(
    padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(moodGroupTitle(group.kind), style: ZText.label),
        const SizedBox(height: 3),
        Text(
          moodGroupLine(group),
          style: ZText.small.copyWith(color: context.z.inkSoft),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            for (final (i, name) in moodGroupNames(group.kind).indexed)
              Expanded(
                child: Padding(
                  // Long names shrink and must not touch.
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: _item(context, name, group.differences[i]),
                ),
              ),
          ],
        ),
      ],
    ),
  );

  Widget _item(BuildContext context, String name, double? difference) {
    final tilt = ((difference ?? 0) / 0.6).clamp(-1.0, 1.0);
    final word = difference == null
        ? 'too few'
        : tilt > 0.3
        ? 'brighter'
        : tilt < -0.3
        ? 'darker'
        : 'as usual';
    final color = tilt > 0.3
        ? context.z.accent
        : tilt < -0.3
        ? context.z.ink
        : context.art.mood.usual;
    return Semantics(
      container: true,
      label: '$name, $word',
      excludeSemantics: true,
      child: Column(
        children: [
          SizedBox(
            height: 31,
            child: Center(
              child: difference == null
                  ? const _Dot()
                  : FittedBox(
                      child: MouthGlyph(
                        tilt: tilt * 0.95,
                        color: color,
                        span: 34,
                        size: const Size(44, 31),
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(name, softWrap: false, style: ZText.tiny),
          ),
        ],
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot();

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: context.art.mood.tooFew,
      shape: BoxShape.circle,
    ),
    child: const SizedBox.square(dimension: 7),
  );
}
