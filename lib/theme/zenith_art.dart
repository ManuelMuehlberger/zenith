import 'package:material_ui/material_ui.dart';

import 'palettes/card_art_palette.dart';
import 'palettes/chart_palette.dart';
import 'palettes/cover_palette.dart';
import 'palettes/figure_palette.dart';
import 'palettes/insight_palettes.dart';
import 'palettes/medal_palettes.dart';
import 'palettes/shadows.dart';
import 'palettes/training_palettes.dart';

/// The colours of the drawings that differ between the appearances. A painter
/// is given its palette and compares it in `shouldRepaint`: each set exists
/// once, so `!=` is enough. A cached picture needs the palette in its key.
@immutable
// policy: allow-public-api the drawings of every screen use it.
class ZArt extends ThemeExtension<ZArt> {
  const ZArt._({
    required this.figure,
    required this.running,
    required this.pickers,
    required this.covers,
    required this.cards,
    required this.medals,
    required this.chart,
    required this.lifted,
    required this.sun,
    required this.mood,
    required this.waves,
    required this.rings,
    required this.shadows,
  });

  static const light = ZArt._(
    figure: FigureTones.inLight,
    running: RunningTones.light,
    pickers: PickerTones.light,
    covers: CoverTones.light,
    cards: CardTones.light,
    medals: MedalTones.light,
    chart: ChartTones.light,
    lifted: LiftedTones.light,
    sun: SunTones.light,
    mood: MoodTones.light,
    waves: WaveTones.light,
    rings: RingTones.light,
    shadows: ShadowTones.light,
  );

  static const dark = ZArt._(
    figure: FigureTones.inDark,
    running: RunningTones.dark,
    pickers: PickerTones.dark,
    covers: CoverTones.dark,
    cards: CardTones.dark,
    medals: MedalTones.dark,
    chart: ChartTones.dark,
    lifted: LiftedTones.dark,
    sun: SunTones.dark,
    mood: MoodTones.dark,
    waves: WaveTones.dark,
    rings: RingTones.dark,
    shadows: ShadowTones.dark,
  );

  final FigureTones figure;
  final RunningTones running;
  final PickerTones pickers;
  final CoverTones covers;
  final CardTones cards;
  final MedalTones medals;
  final ChartTones chart;
  final LiftedTones lifted;
  final SunTones sun;
  final MoodTones mood;
  final WaveTones waves;
  final RingTones rings;
  final ShadowTones shadows;

  @override
  ZArt copyWith() => this;

  @override
  ZArt lerp(ZArt? other, double t) => t < 0.5 ? this : other ?? this;
}

// policy: allow-public-api the drawings of every screen use it.
extension ZenithArt on BuildContext {
  ZArt get art => Theme.of(this).extension<ZArt>()!;
}
