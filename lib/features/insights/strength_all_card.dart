import 'package:material_ui/material_ui.dart';

import '../../domain/wording.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/press.dart';
import 'insight_card.dart';
import 'insights_data.dart';
import 'strength_card_waves.dart';

/// Strength for "All": one wave for each of the most done exercises, thicker
/// the more it has gained, and the gain since the first workout.
class StrengthAllCard extends StatelessWidget {
  const StrengthAllCard({required this.data, required this.onTap, super.key});
  final InsightsData data;
  final VoidCallback onTap;

  static const _height = 180.0;

  /// With the year, as below the sun of the same page.
  String _since(DateTime first) => 'since ${monthName(first)} ${first.year}';

  @override
  Widget build(BuildContext context) {
    final gain = data.strength.gainPercent;
    final value = gain == null ? 'Your start' : percentText(gain);
    final note = gain == null
        ? 'repeat an exercise'
        : _since(data.strength.together.first.date);
    final scaler = MediaQuery.textScalerOf(context);
    // With large text the words get rows of their own above and below.
    final large = scaler.scale(100) >= 130;
    final waves = ExcludeSemantics(
      child: CustomPaint(
        size: const Size(double.infinity, _height),
        painter: StrengthCardPainter(data.strength.exercises, data.today),
      ),
    );
    return ZTap(
      label: 'Strength, $value $note',
      onTap: onTap,
      corner: ZSize.cardCorner,
      onDark: true,
      child: ClipRRect(
        borderRadius: const BorderRadius.all(Radius.circular(ZSize.cardCorner)),
        child: ColoredBox(
          color: WavePalette.ground,
          child: DefaultTextStyle.merge(
            style: ZText.body.copyWith(color: WavePalette.text),
            child: large
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [_title(), waves, _words(context, value, note)],
                  )
                : SizedBox(
                    height: _height,
                    child: Stack(
                      children: [
                        Positioned.fill(child: waves),
                        Positioned(top: 0, left: 0, right: 0, child: _title()),
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: _words(context, value, note),
                        ),
                      ],
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  /// The arrow stands on a disc, so that no wave crosses it.
  Widget _title() => const Padding(
    padding: EdgeInsets.fromLTRB(18, 10, 7, 0),
    child: Row(
      children: [
        Expanded(child: CardTitle('Strength')),
        DecoratedBox(
          decoration: BoxDecoration(
            color: WavePalette.ground,
            shape: BoxShape.circle,
          ),
          child: SizedBox.square(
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
