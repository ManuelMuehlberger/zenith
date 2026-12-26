import 'package:material_ui/material_ui.dart';

import '../../domain/wording.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/card_flight.dart';
import '../../ui/press.dart';
import '../../ui/text_scale.dart';
import 'insight_card.dart';
import 'insights_data.dart';
import 'strength_card_waves.dart';

/// Strength for "All": one wave for each of the most done exercises, thicker
/// the more it has gained, and the gain since the first workout.
class StrengthAllCard extends StatefulWidget {
  const StrengthAllCard({required this.data, required this.onTap, super.key});
  final InsightsData data;
  final VoidCallback onTap;

  static const _height = 180.0;

  @override
  State<StrengthAllCard> createState() => _StrengthAllCardState();
}

class _StrengthAllCardState extends State<StrengthAllCard> {
  late CardWaves _waves = _worked();

  CardWaves _worked() =>
      CardWaves(widget.data.strength.exercises, widget.data.today);

  @override
  void didUpdateWidget(StrengthAllCard old) {
    super.didUpdateWidget(old);
    final (was, now) = (old.data, widget.data);
    if (identical(was.strength.exercises, now.strength.exercises) &&
        DateUtils.isSameDay(was.today, now.today)) {
      return;
    }
    _waves = _worked();
  }

  /// With the year, as below the sun of the same page.
  String _since(DateTime first) => 'since ${monthName(first)} ${first.year}';

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final gain = data.strength.gainPercent;
    final value = gain == null ? 'Your start' : percentText(gain);
    final note = gain == null
        ? 'repeat an exercise'
        : _since(data.strength.together.first.date);
    // With large text the words get rows of their own above and below.
    final large = hasLargeText(context);
    final waves = RepaintBoundary(
      child: CustomPaint(
        size: const Size(double.infinity, StrengthAllCard._height),
        painter: StrengthCardPainter(_waves),
      ),
    );
    final words = DefaultTextStyle.merge(
      style: ZText.body.copyWith(color: WavePalette.text),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _title(context),
          if (large) waves,
          _words(context, value, note),
        ],
      ),
    );
    return CardFace(
      tag: 'strength',
      words: SizedBox(height: StrengthAllCard._height, child: words),
      waves: _waves.waves,
      child: ZTap(
        label: 'Strength, $value $note',
        onTap: widget.onTap,
        corner: ZSize.cardCorner,
        onDark: true,
        child: ClipRRect(
          borderRadius: const BorderRadius.all(
            Radius.circular(ZSize.cardCorner),
          ),
          child: ColoredBox(
            color: context.art.waves.ground,
            child: large
                ? words
                : SizedBox(
                    height: StrengthAllCard._height,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [waves, words],
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  /// The arrow stands on a disc, so that no wave crosses it.
  Widget _title(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(18, 10, 7, 0),
    child: Row(
      children: [
        const Expanded(child: CardTitle('Strength')),
        DecoratedBox(
          decoration: BoxDecoration(
            color: context.art.waves.ground,
            shape: BoxShape.circle,
          ),
          child: const SizedBox.square(
            dimension: 30,
            child: Center(child: CardArrow(WavePalette.text)),
          ),
        ),
      ],
    ),
  );

  Widget _words(BuildContext context, String value, String note) => Padding(
    padding: const EdgeInsets.fromLTRB(18, 0, 12, 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        BigValue(value),
        Text(note, style: ZText.small.copyWith(height: 1.2)),
      ],
    ),
  );
}
