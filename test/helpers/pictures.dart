import 'dart:convert';
import 'dart:typed_data';

/// A JPEG of 8 × 4 pixels from a real encoder.
final Uint8List smallJpeg = base64Decode(
  '/9j/4AAQSkZJRgABAQAASABIAAD/4QBMRXhpZgAATU0AKgAAAAgAAYdpAAQAAAABAAAAGgAAAAAAA6ABAAMAAAABAAEAAKACAAQAAAABAAAACKADAAQAAAABAAAABAAAAAD/7QA4UGhvdG9zaG9wIDMuMAA4QklNBAQAAAAAAAA4QklNBCUAAAAAABDUHYzZjwCyBOmACZjs+EJ+/8AAEQgABAAIAwEiAAIRAQMRAf/EAB8AAAEFAQEBAQEBAAAAAAAAAAABAgMEBQYHCAkKC//EALUQAAIBAwMCBAMFBQQEAAABfQECAwAEEQUSITFBBhNRYQcicRQygZGhCCNCscEVUtHwJDNicoIJChYXGBkaJSYnKCkqNDU2Nzg5OkNERUZHSElKU1RVVldYWVpjZGVmZ2hpanN0dXZ3eHl6g4SFhoeIiYqSk5SVlpeYmZqio6Slpqeoqaqys7S1tre4ubrCw8TFxsfIycrS09TV1tfY2drh4uPk5ebn6Onq8fLz9PX29/j5+v/EAB8BAAMBAQEBAQEBAQEAAAAAAAABAgMEBQYHCAkKC//EALURAAIBAgQEAwQHBQQEAAECdwABAgMRBAUhMQYSQVEHYXETIjKBCBRCkaGxwQkjM1LwFWJy0QoWJDThJfEXGBkaJicoKSo1Njc4OTpDREVGR0hJSlNUVVZXWFlaY2RlZmdoaWpzdHV2d3h5eoKDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8jJytLT1NXW19jZ2uLj5OXm5+jp6vLz9PX29/j5+v/bAEMAAgICAgICAwICAwUDAwMFBgUFBQUGCAYGBgYGCAoICAgICAgKCgoKCgoKCgwMDAwMDA4ODg4ODw8PDw8PDw8PD//bAEMBAgICBAQEBwQEBxALCQsQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEP/dAAQAAf/aAAwDAQACEQMRAD8A/NH4q/8AML/7b/8AsleQ1698Vf8AmF/9t/8A2SvIa/1S+hL/AMmxyn/uN/6kVT9A+l9/ycTM/wDuD/6YpH//2Q==',
);

/// An EXIF block with a camera name, the place where the picture was taken and
/// how to turn it.
List<int> exifBlock(int orientation) {
  List<int> two(int v) => [v & 0xFF, v >> 8];
  List<int> four(int v) => [...two(v & 0xFFFF), ...two(v >> 16)];
  List<int> entry(int tag, int type, int count, int value) => [
    ...two(tag),
    ...two(type),
    ...four(count),
    ...four(value),
  ];
  return [
    ...ascii.encode('II'), 42, 0, ...four(8), ...two(3), //
    ...entry(0x010F, 2, 7, 50),
    ...entry(0x0112, 3, 1, orientation),
    ...entry(0x8825, 4, 1, 58),
    ...four(0),
    ...ascii.encode('SPYCAM'), 0, 0,
    // The directory of the place.
    ...two(1), ...entry(1, 2, 2, 0x4E), ...four(0),
  ];
}

/// [smallJpeg] as a camera writes it, with its place.
Uint8List jpegWithPlace({int orientation = 6, List<int> after = const []}) {
  final block = [...ascii.encode('Exif'), 0, 0, ...exifBlock(orientation)];
  return Uint8List.fromList([
    ...smallJpeg.sublist(0, 2),
    0xFF, 0xE1, 0, block.length + 2, ...block, //
    ...smallJpeg.sublist(2),
    ...after,
  ]);
}

/// Whether [bytes] still says where or with what the picture was taken.
bool tellsThePlace(List<int> bytes) => latin1.decode(bytes).contains('SPYCAM');
