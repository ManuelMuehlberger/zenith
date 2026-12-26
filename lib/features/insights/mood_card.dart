import 'package:material_ui/material_ui.dart';

import '../../domain/insights.dart';
import '../../domain/mood.dart';
import '../../domain/mood_changes.dart';
import '../../domain/mood_wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/card_flight.dart';
import '../../ui/mood_mouths.dart';
import '../../ui/surfaces.dart';
import 'insight_card.dart';

/// Mood on "All": every rated workout woven into a band of mouths, and what
/// changed.
class MoodCard extends StatelessWidget {
  const MoodCard({
    required this.moods,
    required this.first,
    required this.today,
    required this.onTap,
    super.key,
  });

  /// Oldest first, not empty.
  final List<MoodEntry> moods;

  /// The day of the first workout.
  final DateTime first;
  final DateTime today;
  final VoidCallback onTap;

  static const _side = ZSize.cardPadding;

  @override
  Widget build(BuildContext context) {
    final span = moodSpan(Timeframe.all, moods, first: first, today: today);
    final head = moodHead(moods, span);
    final dark = moodTeaser(head, moodChanges(moods, span), span.today);
    final title = moodTitle(head, Timeframe.all);
    final note = dark == null
        ? moodNote(head, Timeframe.all)
        : moodTeaserText(dark);
    final words = _words(context, title, note);
    return CardFace(
      tag: 'mood',
      words: Padding(
        padding: const EdgeInsets.only(top: wovenHeight),
        child: words,
      ),
      child: ZCard(
        surface: ZSurface.orange,
        padding: EdgeInsets.zero,
        semanticLabel: 'Mood, $title, $note',
        onTap: onTap,
        child: ExcludeSemantics(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: wovenHeight,
                child: CustomPaint(painter: _Woven(moods)),
              ),
              words,
            ],
          ),
        ),
      ),
    );
  }

  Widget _words(BuildContext context, String title, String note) => Padding(
    padding: const EdgeInsets.fromLTRB(_side, 14, 14, _side),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(child: Text('Mood', style: ZText.label)),
            CardArrow(context.z.onAccent),
          ],
        ),
        const SizedBox(height: 20),
        Text(
          title,
          style: ZText.title.copyWith(height: 1),
          textScaler: MediaQuery.textScalerOf(
            context,
          ).clamp(maxScaleFactor: 1.3),
        ),
        const SizedBox(height: 6),
        Text(note, style: ZText.small),
      ],
    ),
  );
}

class _Woven extends CustomPainter {
  _Woven(this.moods);
  final List<MoodEntry> moods;

  @override
  void paint(Canvas canvas, Size size) => paintMouths(
    canvas,
    wovenMouths([for (final entry in moods) entry.mood], size.width),
  );

  @override
  bool shouldRepaint(_Woven old) => old.moods != moods;
}
