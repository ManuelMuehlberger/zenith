import 'package:material_ui/material_ui.dart';

import '../../domain/insights.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/press.dart';

/// The time the orange card of an exercise looks back, with the gain in it. A
/// tap goes on to the next one of [choices].
class SpanButton extends StatelessWidget {
  const SpanButton({
    required this.frame,
    required this.words,
    required this.onChanged,
    this.gain,
    this.choices = Timeframe.values,
    this.atEnd = true,
    super.key,
  });
  final Timeframe frame;
  final List<Timeframe> choices;

  /// `+5 kg`
  final String? gain;

  /// `in 4 weeks`
  final String words;
  final ValueChanged<Timeframe> onChanged;

  /// Whether the texts end at the right, as beside the number.
  final bool atEnd;

  static const double side = 10;
  static const double _tint = 0.09;

  Timeframe get _next => choices[(choices.indexOf(frame) + 1) % choices.length];

  @override
  Widget build(BuildContext context) => ZTap(
    label: 'Timeframe, now ${frame.label}. Change it',
    value: [?gain, words].join(' '),
    onTap: () => onChanged(_next),
    corner: ZSize.trainingCorner,
    child: Container(
      constraints: const BoxConstraints(minHeight: ZSize.touch),
      padding: const EdgeInsets.symmetric(horizontal: side, vertical: 5),
      decoration: BoxDecoration(
        color: context.z.onAccent.withValues(alpha: _tint),
        borderRadius: const BorderRadius.all(
          Radius.circular(ZSize.trainingCorner),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: atEnd
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [
          if (gain case final gain?) Text(gain, style: ZText.label),
          Text(words, style: ZText.small),
        ],
      ),
    ),
  );
}
