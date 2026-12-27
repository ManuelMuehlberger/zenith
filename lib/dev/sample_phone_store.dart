import 'package:flutter/foundation.dart';

import '../domain/appearance.dart';
import '../domain/insights.dart';
import '../domain/stores.dart';

/// The settings of a sample phone, kept as long as the app runs.
// policy: allow-public-api one of the sample stores.
class SamplePhoneStore extends ChangeNotifier implements PhoneStore {
  SamplePhoneStore(this.now);
  final Clock now;

  @override
  DateTime? lastBackup;

  @override
  Future<void> noteBackup() async {
    lastBackup = now();
    notifyListeners();
  }

  @override
  Timeframe? timeframe;

  @override
  Future<void> chooseTimeframe(Timeframe frame) async {
    timeframe = frame;
    notifyListeners();
  }

  @override
  Appearance appearance = Appearance.automatic;

  @override
  Future<void> chooseAppearance(Appearance chosen) async {
    appearance = chosen;
    notifyListeners();
  }

  @override
  bool vibratesOnTouch = true;

  @override
  Future<void> chooseVibration(bool onTouch) async {
    vibratesOnTouch = onTouch;
    notifyListeners();
  }
}
