import 'package:material_ui/material_ui.dart';

import '../../domain/history.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/awards.dart';
import '../../ui/icons.dart';
import '../../ui/medals.dart';
import '../../ui/press.dart';
import '../../ui/text_scale.dart';

const _corner = 20.0;
const _largeMedal = 92.0;
const _smallMedal = 68.0;

/// How far the medal in front stands to the right of the one behind it.
const _behind = 20.0;

/// What one exercise won: a new best, a body weight medal or both.
// policy: allow-public-api the data of a coloured row.
typedef ExerciseMedals = ({MedalLook? best, Award? body});

/// The row of an exercise with a medal, on the colour of the medal in front.
/// With [small], for a workout full of medals, it is lower and says the new
/// best in its second line.
// policy: allow-public-api a part of the exercises card.
class MedalRow extends StatelessWidget {
  const MedalRow(
    this.done, {
    required this.medals,
    required this.lifted,
    required this.small,
    required this.onTap,
    super.key,
  });
  final PastExercise done;
  final ExerciseMedals medals;
  final String lifted;
  final bool small;
  final VoidCallback onTap;

  /// What was won, as the pill and the screen reader say it.
  String get _won => medals.best != null ? 'New best' : medals.body!.title;

  List<String> get _all => [
    if (medals.best != null) 'New best',
    ?medals.body?.title,
  ];

  @override
  Widget build(BuildContext context) {
    final front = medals.body?.look ?? medals.best!;
    // With large text the medal moves below the name (TY7).
    final stacked = hasLargeText(context);
    return ZTap(
      label: 'Correct ${done.exercise.name}, $lifted',
      value: _all.join(', '),
      corner: _corner,
      onTap: onTap,
      child: Container(
        constraints: BoxConstraints(minHeight: small ? 80 : 112),
        padding: const EdgeInsets.fromLTRB(8, 6, 10, 6),
        decoration: medalGround(
          front.ground,
          _corner,
          tones: context.art.medals,
        ),
        child: stacked
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 8,
                children: [
                  Row(children: _words(context)),
                  Center(child: _pictures()),
                ],
              )
            : Row(
                children: [
                  ..._words(context),
                  const SizedBox(width: 8),
                  _pictures(),
                ],
              ),
      ),
    );
  }

  List<Widget> _words(BuildContext context) => [
    EquipmentIcon(
      done.exercise.equipment,
      color: context.z.card.withValues(alpha: 0.72),
    ),
    const SizedBox(width: 12),
    Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            done.exercise.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: ZText.name.copyWith(color: context.z.ink),
          ),
          Text(
            small ? '$_won, $lifted' : lifted,
            style: ZText.small.copyWith(color: context.z.onSteelSoft),
          ),
          if (!small) ...[const SizedBox(height: 8), _Pill(_won)],
        ],
      ),
    ),
  ];

  Widget _pictures() {
    final size = small ? _smallMedal : _largeMedal;
    final looks = [?medals.best, ?medals.body?.look];
    return SizedBox(
      width: size + (looks.length - 1) * _behind,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (final (i, look) in looks.indexed)
            Positioned(
              left: i * _behind,
              child: Medal(look, size: size),
            ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 32),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
    decoration: ShapeDecoration(
      color: context.z.accent,
      shape: const StadiumBorder(),
    ),
    child: Center(
      widthFactor: 1,
      heightFactor: 1,
      child: Text(
        text,
        style: ZText.smallStrong.copyWith(color: context.z.onAccent),
      ),
    ),
  );
}

/// The medals without an exercise, two in a line. One alone takes it all.
// policy: allow-public-api a part of the exercises card.
class MedalTiles extends StatelessWidget {
  const MedalTiles({required this.awards, required this.onOpen, super.key});
  final List<Award> awards;
  final ValueChanged<Award> onOpen;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 8,
    children: [
      for (var i = 0; i < awards.length; i += 2)
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              for (final award in awards.skip(i).take(2))
                Expanded(child: _tile(context, award)),
            ],
          ),
        ),
    ],
  );

  Widget _tile(BuildContext context, Award award) {
    final look = award.look!;
    final stacked = hasLargeText(context);
    // "weeks in a row" is more than the tile holds.
    final unit = award.kind == AwardKind.weeks ? 'weeks' : award.unit;
    final words = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(award.value, style: ZText.heading.copyWith(color: context.z.ink)),
        Text(unit, style: ZText.small.copyWith(color: context.z.onSteelSoft)),
      ],
    );
    final medal = Medal(look, size: _smallMedal);
    return ZTap(
      label: 'Medal, ${award.title}',
      corner: _corner,
      onTap: () => onOpen(award),
      child: Container(
        constraints: const BoxConstraints(minHeight: 80),
        padding: const EdgeInsets.fromLTRB(14, 6, 8, 6),
        decoration: medalGround(
          look.ground,
          _corner,
          tones: context.art.medals,
        ),
        child: stacked
            ? Column(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 8,
                children: [words, medal],
              )
            : Row(
                spacing: 8,
                children: [
                  Expanded(child: words),
                  medal,
                ],
              ),
      ),
    );
  }
}
