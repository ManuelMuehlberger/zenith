import 'package:material_ui/material_ui.dart';

/// As Android 14 and later: the full setting up to a size of 12, then less and
/// less, and nothing from 100 on.
class AndroidTextScaler extends TextScaler {
  const AndroidTextScaler(this.setting);
  final double setting;

  @override
  double scale(double fontSize) {
    if (fontSize <= 12) return fontSize * setting;
    if (fontSize >= 100) return fontSize;
    final small = 12 * setting;
    return small + (100 - small) * (fontSize - 12) / 88;
  }

  @override
  double get textScaleFactor => setting;
}
