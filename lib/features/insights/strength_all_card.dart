import 'package:material_ui/material_ui.dart';

import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/charts.dart';
import '../../ui/surfaces.dart';
import 'insight_card.dart';
import 'insights_data.dart';

/// Strength for "All": the gain and the curve since the first workout. Its
/// design is still open, so it has a file of its own.
class StrengthAllCard extends StatelessWidget {
  const StrengthAllCard({required this.data, required this.onTap, super.key});
  final InsightsData data;
  final VoidCallback onTap;

  static const _side = ZSize.cardPadding;

  /// With the year, as below the sun of the same page.
  String _since(DateTime first) => 'since ${monthName(first)} ${first.year}';

  @override
  Widget build(BuildContext context) {
    final gain = data.strength.gainPercent;
    final biggest = data.strength.exercises.firstOrNull;
    return InsightCard(
      surface: ZSurface.night,
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(_side, 16, _side, 18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const CardTitle('Strength'),
          const SizedBox(height: 16),
          if (gain != null) ...[_curve(), const SizedBox(height: 16)],
          ValueWithNote(
            percentText(gain),
            gain == null
                ? 'repeat an exercise first'
                : _since(data.strength.together.first.date),
          ),
          // A loss is no gain to name.
          if (gain != null && (biggest?.gainPercent ?? 0).round() > 0) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.only(top: 12),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: context.z.nightRaised)),
              ),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 12,
                children: [
                  Text(
                    'Biggest gain',
                    style: ZText.small.copyWith(color: context.z.onNightSoft),
                  ),
                  Text(
                    '${biggest!.exercise.name} '
                    '${percentText(biggest.gainPercent)}',
                    style: ZText.smallStrong,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// The card says its value, so the line is only a picture.
  Widget _curve() => Padding(
    padding: const EdgeInsets.only(right: _side),
    child: ExcludeSemantics(
      child: ZLine(
        points: data.strength.together,
        highlightFrom: data.today,
        height: 92,
        axes: false,
        onDark: true,
        until: data.today,
        semanticLabel: 'Strength',
      ),
    ),
  );
}
