import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/ui/awards.dart';
import 'package:zenith/ui/medals.dart';

void main() {
  test('the card of a medal has its colours and the given corner', () {
    final box = medalGround(MedalGround.gold, 20);

    expect(box.gradient!.colors, MedalGround.gold.colors);
    expect(box.borderRadius, BorderRadius.circular(20));
  });
}
