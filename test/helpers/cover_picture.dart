import 'dart:io';
import 'dart:typed_data';

/// Writes a drawn landscape, 40 wide and 30 high, as a BMP at [path]: blue on
/// top, green below, with a sun. It stands for a picture of a person's own.
void writeCoverPicture(String path, {int width = 40, int height = 30}) {
  final row = (width * 3 + 3) & ~3;
  final bytes = ByteData(54 + row * height)
    ..setUint16(0, 0x4D42, Endian.little)
    ..setUint32(2, 54 + row * height, Endian.little)
    ..setUint32(10, 54, Endian.little)
    ..setUint32(14, 40, Endian.little)
    ..setInt32(18, width, Endian.little)
    // Negative: the first row is the top one.
    ..setInt32(22, -height, Endian.little)
    ..setUint16(26, 1, Endian.little)
    ..setUint16(28, 24, Endian.little);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final sun =
          (x - width * 0.68) * (x - width * 0.68) +
              (y - height * 0.3) * (y - height * 0.3) <
          height * height / 40;
      final (r, g, b) = sun
          ? (255, 214, 90)
          : y > height * (0.55 + 0.15 * (x / width - 0.5).abs())
          ? (38, 120, 80)
          : (90, 150, 220);
      final at = 54 + y * row + x * 3;
      bytes
        ..setUint8(at, b)
        ..setUint8(at + 1, g)
        ..setUint8(at + 2, r);
    }
  }
  File(path).writeAsBytesSync(bytes.buffer.asUint8List());
}
