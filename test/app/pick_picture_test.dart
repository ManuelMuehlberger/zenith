import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:zenith/app/pick_picture.dart';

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

  test('shrinks to the side that is asked for', () async {
    final library = _Library(() async => null);

    await pickFromLibrary(picker: library, longestSide: 1024);

    expect(library.asked.sublist(1, 3), [1024.0, 1024.0]);
  });
}
