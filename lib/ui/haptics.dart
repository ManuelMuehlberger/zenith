import 'package:flutter/services.dart';

/// The vibration on touch, the only place for it, so that "Vibrate on touch" in
/// Profile switches all of it off. The end of a rest has its own setting and
/// does not come through here.
// policy: allow-public-api every touch that vibrates calls it.
abstract final class Haptics {
  /// What Profile says.
  static var on = true;

  static Future<void> lightImpact() => _when(HapticFeedback.lightImpact);
  static Future<void> mediumImpact() => _when(HapticFeedback.mediumImpact);
  static Future<void> heavyImpact() => _when(HapticFeedback.heavyImpact);
  static Future<void> selectionClick() => _when(HapticFeedback.selectionClick);

  static Future<void> _when(Future<void> Function() vibrate) async {
    if (on) await vibrate();
  }
}
