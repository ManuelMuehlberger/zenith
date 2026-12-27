import 'package:material_ui/material_ui.dart';

import '../../domain/wording.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/awards.dart';
import '../../ui/charts.dart';
import '../../ui/medals.dart';
import '../../ui/press.dart';
import '../../ui/surfaces.dart';
import '../../ui/text_scale.dart';
import 'finish_data.dart';
import 'reveal.dart';

const _medalSize = 104.0;
const _tileHeight = 184.0;
const _wideHeight = 96.0;

/// Where the disc of this workout is: still to come, dropping or in place.
enum DiscPhase { waiting, dropping, landed }

/// A new best or the first workout beside the week. Without either the week
/// takes the full width.
class Highlights extends StatelessWidget {
  const Highlights({
    required this.data,
    required this.reveal,
    required this.disc,
    required this.onMedal,
    super.key,
  });
  final FinishData data;
  final Animation<double> reveal;
  final DiscPhase disc;

  /// A tap on the medal tile.
  final VoidCallback onMedal;

  Widget? _medal() {
    if (data.isFirst) {
      final look = MedalLook.workouts(1);
      return _MedalTile(
        reveal: reveal,
        ground: look.ground,
        medal: Medal(look, size: _medalSize),
        title: 'First workout',
        lines: const ['Well done'],
        onTap: onMedal,
      );
    }
    final bests = data.summary.newBests;
    if (bests.isEmpty) return null;
    final best = bests.first;
    final value = weightText(
      best.kg,
      data.unit,
      withUnit: false,
      equipment: best.exercise.equipment,
    );
    final look = MedalLook.newBest(value, count: best.count);
    final amount = '$value ${data.unit.name}';
    return _MedalTile(
      reveal: reveal,
      ground: look.ground,
      medal: Medal(look, size: _medalSize),
      said: amount,
      title: 'New best',
      lines: [
        best.exercise.name,
        if (bests.length > 1) 'and ${bests.length - 1} more',
      ],
      onTap: onMedal,
    );
  }

  @override
  Widget build(BuildContext context) {
    final medal = _medal();
    final week = Rise(
      reveal: reveal,
      order: medal == null ? 0 : 1,
      child: WeekCard(
        done: data.summary.doneThisWeek,
        goal: data.weeklyGoal,
        disc: disc,
        wide: medal == null,
      ),
    );
    if (medal == null) return week;
    final first = Rise(reveal: reveal, child: medal);
    // Large text stacks the tiles (TY7).
    if (hasLargeText(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: ZSize.gap,
        children: [first, week],
      );
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: ZSize.gap,
        children: [
          Expanded(child: first),
          Expanded(child: week),
        ],
      ),
    );
  }
}

/// A half-width tile whose parts spread over its height.
class _Tile extends StatelessWidget {
  const _Tile({required this.children, this.ground});
  final List<Widget> children;

  /// The colour of a medal, white without one.
  final MedalGround? ground;

  @override
  Widget build(BuildContext context) {
    final content = ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: _tileHeight - 2 * ZSize.tilePadding,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
    const padding = EdgeInsets.all(ZSize.tilePadding);
    final ground = this.ground;
    return MergeSemantics(
      child: ground == null
          ? ZCard(padding: padding, child: content)
          : Container(
              padding: padding,
              decoration: medalGround(
                ground,
                ZSize.cardCorner,
                tones: context.art.medals,
              ),
              child: content,
            ),
    );
  }
}

class _MedalTile extends StatelessWidget {
  const _MedalTile({
    required this.reveal,
    required this.ground,
    required this.medal,
    required this.title,
    required this.lines,
    required this.onTap,
    this.said,
  });
  final Animation<double> reveal;
  final MedalGround ground;
  final Widget medal;
  final String title;
  final List<String> lines;
  final VoidCallback onTap;

  /// What a screen reader adds for the number on the medal.
  final String? said;

  Color _title(ZColors z) => ground == MedalGround.peach ? z.onPeach : z.ink;
  Color _line(ZColors z) => switch (ground) {
    MedalGround.gold => z.onGoldSoft,
    _ => z.onSteelSoft,
  };

  @override
  Widget build(BuildContext context) => ZTap(
    label: [title, ...lines, ?said].join(', '),
    corner: ZSize.cardCorner,
    onTap: onTap,
    child: _content(context),
  );

  Widget _content(BuildContext context) => _Tile(
    ground: ground,
    children: [
      Center(
        child: Stamp(reveal: reveal, child: medal),
      ),
      Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: ZText.label.copyWith(color: _title(context.z))),
          for (final line in lines)
            Text(
              line,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: ZText.small.copyWith(color: _line(context.z)),
            ),
        ],
      ),
    ],
  );
}

/// One disc per workout of this week, the one of this workout drops in.
class WeekCard extends StatelessWidget {
  const WeekCard({
    required this.done,
    required this.goal,
    required this.disc,
    required this.wide,
    super.key,
  });
  final int done;
  final int goal;
  final DiscPhase disc;
  final bool wide;

  static const _reached = 'Weekly goal reached';

  Widget _discs() => ExcludeSemantics(
    // More discs than fit shrink instead of wrapping.
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: GoalDiscs(
        done: disc == DiscPhase.waiting ? done - 1 : done,
        goal: goal,
        landing: disc == DiscPhase.dropping ? done - 1 : null,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => wide ? _wide(context) : _half();

  Widget _half() {
    final value = done > goal ? countText(done, 'workout') : '$done of $goal';
    final word = goal == 1 ? 'workout' : 'workouts';
    return _Tile(
      children: [
        const Text('This week', style: ZText.label),
        Center(child: _discs()),
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(value, style: ZText.heading),
            ),
            Text(done >= goal ? _reached : word, style: ZText.small),
          ],
        ),
      ],
    );
  }

  Widget _wide(BuildContext context) {
    final line = done > goal
        ? countText(done, 'workout')
        : done == goal
        ? _reached
        : '$done of ${countText(goal, 'workout')}';
    final text = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 2,
      children: [
        const Text('This week', style: ZText.label),
        Text(line, style: ZText.small),
      ],
    );
    final stacked = hasLargeText(context);
    return MergeSemantics(
      child: ZCard(
        padding: const EdgeInsets.symmetric(horizontal: 18),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: _wideHeight),
          child: stacked
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 12,
                    children: [text, _discs()],
                  ),
                )
              : Row(
                  spacing: 12,
                  children: [
                    Expanded(child: text),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 190),
                      child: _discs(),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
