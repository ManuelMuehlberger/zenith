import 'package:material_ui/material_ui.dart';

import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/icons.dart';
import '../../ui/mood_mouths.dart';
import '../../ui/press.dart';

/// The five moods from Great to Bad with how often they were. A tap on one
/// lets it stand out.
class MoodLegend extends StatelessWidget {
  const MoodLegend({
    required this.moods,
    required this.only,
    required this.onTap,
    super.key,
  });

  /// The moods that are counted.
  final List<int> moods;
  final int? only;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 8),
    child: Row(
      children: [
        for (var mood = 5; mood >= 1; mood--)
          Expanded(child: _mood(context, mood)),
      ],
    ),
  );

  Widget _mood(BuildContext context, int mood) {
    final count = moods.where((m) => m == mood).length;
    final chosen = only == mood;
    // A mood that never was cannot be chosen.
    final active = count > 0 || chosen;
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);
    return ZTap(
      label: '${moodWord(mood)}, $count',
      selected: chosen,
      corner: 20,
      onTap: active ? () => onTap(mood) : null,
      child: Opacity(
        opacity: active ? 1 : 0.45,
        child: Container(
          constraints: const BoxConstraints(minHeight: 76),
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
          decoration: BoxDecoration(
            color: chosen ? MoodPalette.chosen : null,
            borderRadius: const BorderRadius.all(Radius.circular(20)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              MouthGlyph(
                tilt: MouthGlyph.tiltOf(mood),
                color: MoodPalette.mouths[mood - 1],
                size: const Size(34, 24),
              ),
              const SizedBox(height: 3),
              Text(
                '$count',
                textScaler: scaler,
                style: ZText.label.copyWith(
                  height: 1.1,
                  fontVariations: const [FontVariation('wght', 800)],
                ),
              ),
              // A long name shrinks instead of breaking on a narrow phone.
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  moodWord(mood),
                  softWrap: false,
                  textScaler: scaler,
                  style: ZText.tiny,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
