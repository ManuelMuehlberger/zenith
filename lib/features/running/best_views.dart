import 'package:material_ui/material_ui.dart';

import '../../domain/session.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/medals/medal.dart';
import '../../ui/medals/medal_look.dart';
import '../../ui/medals/turning_medal.dart';
import 'card_sizes.dart';
import 'new_best.dart';
import 'running_controller.dart';

/// Below the name: the best, or "New best" while the wheel beats it.
// policy: allow-public-api part of the card of a strength exercise
class BestLine extends StatelessWidget {
  const BestLine({
    required this.controller,
    required this.exercise,
    required this.set,
    super.key,
  });
  final RunningController controller;
  final SessionExercise exercise;
  final SessionSet set;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller.drafts,
    builder: (context, _) {
      final hint = bestHint(controller, exercise, set);
      final z = context.z;
      return _Fading(
        child: Text(
          hint?.text ?? '',
          key: ValueKey(hint?.text),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: hint?.isNew ?? false
              ? ZText.smallStrong.copyWith(color: z.peachOnDark)
              : ZText.small.copyWith(color: z.onNightSoft),
        ),
      );
    },
  );
}

/// The small medal without a number, while the wheel shows a new best.
// policy: allow-public-api part of the card of a strength exercise
class BestMedal extends StatelessWidget {
  const BestMedal({
    required this.controller,
    required this.exercise,
    required this.set,
    super.key,
  });
  final RunningController controller;
  final SessionExercise exercise;
  final SessionSet set;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller.drafts,
    builder: (context, _) {
      final hint = bestHint(controller, exercise, set);
      return _Fading(
        child: hint?.isNew ?? false
            ? Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Medal(
                  MedalLook.newBest('', count: hint!.count),
                  size: smallMedal,
                ),
              )
            : const SizedBox.shrink(),
      );
    },
  );
}

class _Fading extends StatelessWidget {
  const _Fading({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: ZMotion.calm(context) ? Duration.zero : ZMotion.note,
    layoutBuilder: (current, previous) => Stack(
      alignment: Alignment.centerLeft,
      children: [...previous, ?current],
    ),
    child: child,
  );
}

/// The words beside the medal of the break.
// policy: allow-public-api measured by the break card and shown by its medal
class BestWords {
  const BestWords({required this.set, required this.line, this.since});

  /// [shownOn] is the exercise of the card. Another one than that of the set
  /// is named.
  factory BestWords.of(
    BreakBest best,
    String shownOn,
    RunningController controller,
  ) {
    final unit = controller.unit;
    final set = setText(best.entry, unit, equipment: best.exercise.equipment);
    final change = shownWeightChange(best.before.kg, best.entry.kg, unit);
    final day = dateText(best.before.date, controller.stores.now());
    return BestWords(
      set: set,
      line: shownOn == best.exerciseId ? set : '${best.exercise.name}, $set',
      // Nothing to be up from after a time without weight (ST7).
      since: best.before.kg == 0
          ? null
          : '+${numberText(change)} ${unit.name} since $day',
    );
  }

  /// `62.5 kg × 8`
  final String set;
  final String line;
  final String? since;

  static const title = 'New best';

  /// What is measured to fit the medal beside.
  List<(String, TextStyle)> get lines => [
    (title, ZText.title),
    (line, ZText.label),
    if (since case final since?) (since, ZText.small),
  ];
}

/// The words of a new best and its medal, which the finger turns.
// policy: allow-public-api part of the break card
class BreakMedal extends StatefulWidget {
  const BreakMedal({
    required this.best,
    required this.words,
    required this.size,
    super.key,
  });
  final BreakBest best;
  final BestWords words;
  final double size;

  @override
  State<BreakMedal> createState() => _BreakMedalState();
}

class _BreakMedalState extends State<BreakMedal> {
  /// The entrance plays once, also when the card was away for a sheet.
  late final bool _entrance;

  @override
  void initState() {
    super.initState();
    _entrance = !widget.best.logged.played;
    widget.best.logged.played = true;
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: cardPad),
    child: Row(
      spacing: medalTextGap,
      children: [
        Expanded(child: _Words(widget.words)),
        TurningMedal(
          _medal(widget.best.entry.kg, widget.best.before.count + 1),
          size: widget.size,
          label: 'New best medal',
          before: widget.best.before.kg == 0
              ? null
              : _medal(widget.best.before.kg, widget.best.before.count),
          entrance: _entrance,
        ),
      ],
    ),
  );

  MedalLook _medal(double kg, int count) => MedalLook.newBest(
    numberText(shownWeight(kg, widget.best.unit)),
    count: count,
  );
}

class _Words extends StatelessWidget {
  const _Words(this.words);
  final BestWords words;

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(BestWords.title, style: ZText.title.copyWith(color: z.onNight)),
        const SizedBox(height: 8),
        Text(words.line, style: ZText.label.copyWith(color: z.onNight)),
        if (words.since case final since?) ...[
          const SizedBox(height: 2),
          Text(since, style: ZText.small.copyWith(color: z.onNightSoft)),
        ],
      ],
    );
  }
}
