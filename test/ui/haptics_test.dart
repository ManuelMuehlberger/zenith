import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/ui/haptics.dart';

void main() {
  testWidgets('vibrates only while it is on', (tester) async {
    final felt = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') felt.add(call.arguments);
        return null;
      },
    );
    addTearDown(() => Haptics.on = true);
    Future<void> all() async {
      await Haptics.lightImpact();
      await Haptics.mediumImpact();
      await Haptics.heavyImpact();
      await Haptics.selectionClick();
    }

    Haptics.on = false;
    await all();
    expect(felt, isEmpty);

    Haptics.on = true;
    await all();
    expect(felt, [
      'HapticFeedbackType.lightImpact',
      'HapticFeedbackType.mediumImpact',
      'HapticFeedbackType.heavyImpact',
      'HapticFeedbackType.selectionClick',
    ]);
  });
}
