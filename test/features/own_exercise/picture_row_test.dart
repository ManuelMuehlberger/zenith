import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:zenith/features/own_exercise/picture_row.dart';

import '../../helpers/redesign_checks.dart';
import 'own_exercise_harness.dart';

class _Library extends ImagePicker {
  _Library(this.answer);
  final Future<XFile?> Function() answer;
  final asked = <Object?>[];

  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) {
    asked.addAll([
      source,
      maxWidth,
      maxHeight,
      imageQuality,
      requestFullMetadata,
    ]);
    return answer();
  }
}

void main() {
  test('asks the library for a shrunk picture without metadata', () async {
    final library = _Library(() async => XFile('/picked.jpg'));

    expect(await pickFromLibrary(picker: library), '/picked.jpg');
    expect(library.asked, [ImageSource.gallery, 1200.0, 1200.0, 85, false]);
  });

  test('cancelling gives no picture, a refusal throws', () async {
    expect(await pickFromLibrary(picker: _Library(() async => null)), isNull);
    await expectLater(
      pickFromLibrary(
        picker: _Library(
          () => Future.error(PlatformException(code: 'invalid_image')),
        ),
      ),
      throwsA(isA<PlatformException>()),
    );
  });

  testWidgets('adds without a picture, removes with one', (tester) async {
    final calls = <String>[];
    PictureRow row(String? path) => PictureRow(
      path: path,
      onAdd: () => calls.add('add'),
      onRemove: () => calls.add('remove'),
    );

    await pumpZ(tester, row(null));
    await tap(tester, 'Add a picture');
    await pumpZ(tester, row('/nowhere.jpg'));
    // A button of its own, not the whole card.
    expect(
      tester.getSemantics(find.bySemanticsLabel('Remove')).label,
      'Remove',
    );
    await tap(tester, 'Remove');

    expect(calls, ['add', 'remove']);
    await expectAccessibleTargets(tester);
    await expectFitsLargeText(tester, row('/nowhere.jpg'));
  });
}
