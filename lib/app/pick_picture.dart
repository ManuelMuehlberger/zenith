import 'package:image_picker/image_picker.dart';

/// Returns the path of a picture, or null when none was picked.
typedef PickImage = Future<String?> Function();

/// The library of the phone. A large picture is shrunk to [longestSide], as
/// backups hold it. Without the full metadata no access to the library is asked
/// for.
Future<String?> pickFromLibrary({
  ImagePicker? picker,
  double longestSide = 1200,
}) async => (await (picker ?? ImagePicker()).pickImage(
  source: ImageSource.gallery,
  maxWidth: longestSide,
  maxHeight: longestSide,
  imageQuality: 85,
  requestFullMetadata: false,
))?.path;
