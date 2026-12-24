import 'dart:typed_data';

import 'package:flutter/foundation.dart';

/// [picture] without what is written about it, such as the place where it was
/// taken, when and with which camera. The image itself and how it is turned
/// stay. Returns [picture] itself when there is nothing to remove, or when it
/// is no JPEG, PNG, WebP or HEIC that can be read to its end.
// policy: allow-public-api used by the pictures of own exercises and backups.
Uint8List withoutMetadata(Uint8List picture) {
  try {
    final clean = switch (picture) {
      [0xFF, 0xD8, 0xFF, ...] => _jpeg(picture),
      [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, ...] => _png(picture),
      _ when _is(picture, 0, 'RIFF') && _is(picture, 8, 'WEBP') => _webp(
        picture,
      ),
      _ when _is(picture, 4, 'ftyp') => _heic(picture),
      _ => picture,
    };
    return listEquals(clean, picture) ? picture : clean;
  } on RangeError {
    // A broken file stays as it is, it may be the only copy.
    return picture;
  } on FormatException {
    return picture;
  }
}

bool _is(Uint8List bytes, int at, String text) {
  if (at + text.length > bytes.length) return false;
  for (var i = 0; i < text.length; i++) {
    if (bytes[at + i] != text.codeUnitAt(i)) return false;
  }
  return true;
}

/// The number of [size] bytes at [at], the largest byte first unless [little].
int _number(Uint8List bytes, int at, int size, {bool little = false}) {
  var value = 0;
  for (var i = 0; i < size; i++) {
    value = value << 8 | bytes[at + (little ? size - 1 - i : i)];
  }
  return value;
}

/// How the EXIF block that starts at [at] says to turn the picture, 1 to 8.
int _orientation(Uint8List bytes, int at) {
  final little = _is(bytes, at, 'II');
  if (!little && !_is(bytes, at, 'MM')) return 1;
  int read(int offset, int size) =>
      _number(bytes, at + offset, size, little: little);
  final directory = read(4, 4);
  for (var i = 0; i < read(directory, 2); i++) {
    final entry = directory + 2 + 12 * i;
    if (read(entry, 2) != 0x0112) continue;
    final value = read(entry + 8, 2);
    return value >= 1 && value <= 8 ? value : 1;
  }
  return 1;
}

/// An EXIF block that says nothing but how to turn the picture.
List<int> _onlyOrientation(int orientation) => [
  // Little endian, the only directory at 8, with one entry.
  0x49, 0x49, 42, 0, 8, 0, 0, 0, 1, 0,
  0x12, 0x01, 3, 0, 1, 0, 0, 0, orientation, 0, 0, 0,
  0, 0, 0, 0,
];

/// Keeps the image data, the colour profile and what says how colours are
/// meant. Everything after the end of the image goes, phones put a second
/// picture or a video there.
Uint8List _jpeg(Uint8List bytes) {
  final out = BytesBuilder()..add(const [0xFF, 0xD8]);
  int? orientation;
  var at = 2;
  var headerEnd = 2;
  while (at < bytes.length) {
    if (bytes[at] != 0xFF) throw const FormatException('No marker');
    while (bytes[at + 1] == 0xFF) {
      at++;
    }
    final marker = bytes[at + 1];
    if (marker == 0xD9) {
      out.add(const [0xFF, 0xD9]);
      break;
    }
    final end = at + 2 + _number(bytes, at + 2, 2);
    final segment = Uint8List.sublistView(bytes, at, end);
    if (marker == 0xE1 && _is(segment, 4, 'Exif\u0000\u0000')) {
      // Readers take the first block.
      orientation ??= _orientation(segment, 10);
    }
    final isData = (marker < 0xE0 || marker > 0xEF) && marker != 0xFE;
    final isJfif = marker == 0xE0 && _is(segment, 4, 'JFIF\u0000');
    if (isData ||
        isJfif ||
        (marker == 0xE2 && _is(segment, 4, 'ICC_PROFILE\u0000')) ||
        (marker == 0xEE && _is(segment, 4, 'Adobe'))) {
      out.add(segment);
      // JFIF has to stay first.
      if (isJfif && out.length == 2 + segment.length) headerEnd = out.length;
    }
    at = end;
    if (marker == 0xDA) {
      final next = _nextMarker(bytes, at);
      out.add(Uint8List.sublistView(bytes, at, next));
      at = next;
    }
  }
  final clean = out.takeBytes();
  if (orientation == null || orientation == 1) return clean;
  return Uint8List.fromList([
    ...Uint8List.sublistView(clean, 0, headerEnd),
    0xFF,
    0xE1,
    0,
    34,
    ...'Exif'.codeUnits,
    0,
    0,
    ..._onlyOrientation(orientation),
    ...Uint8List.sublistView(clean, headerEnd),
  ]);
}

/// Where the image data that starts at [at] ends.
int _nextMarker(Uint8List bytes, int at) {
  for (var i = at; i + 1 < bytes.length; i++) {
    if (bytes[i] != 0xFF) continue;
    final next = bytes[i + 1];
    // A plain 0xFF of the data, a restart or a fill byte.
    if (next == 0 || next == 0xFF || (next >= 0xD0 && next <= 0xD7)) continue;
    return i;
  }
  return bytes.length;
}

/// The chunks that change how the picture looks.
const _pngChunks = {
  'IHDR', 'PLTE', 'IDAT', 'IEND', 'tRNS', 'cHRM', 'gAMA', 'iCCP', 'sBIT', //
  'sRGB', 'cICP', 'bKGD', 'pHYs', 'acTL', 'fcTL', 'fdAT',
};

Uint8List _png(Uint8List bytes) {
  final kept = <(String, Uint8List)>[];
  var orientation = 1;
  var at = 8;
  while (true) {
    final length = _number(bytes, at, 4);
    final type = String.fromCharCodes(bytes, at + 4, at + 8);
    final end = at + 12 + length;
    final chunk = Uint8List.sublistView(bytes, at, end);
    if (type == 'eXIf') orientation = _orientation(chunk, 8);
    if (_pngChunks.contains(type)) kept.add((type, chunk));
    if (type == 'IEND') break;
    at = end;
  }
  final out = BytesBuilder()..add(Uint8List.sublistView(bytes, 0, 8));
  for (final (type, chunk) in kept) {
    out.add(chunk);
    if (type == 'IHDR' && orientation != 1) {
      final data = [...'eXIf'.codeUnits, ..._onlyOrientation(orientation)];
      out.add([..._bytesOf(data.length - 4), ...data, ..._bytesOf(_crc(data))]);
    }
  }
  return out.takeBytes();
}

/// [value] in 4 bytes, the largest first unless [little].
List<int> _bytesOf(int value, {bool little = false}) {
  final bytes = [for (var i = 24; i >= 0; i -= 8) value >> i & 0xFF];
  return little ? bytes.reversed.toList() : bytes;
}

int _crc(List<int> data) {
  var crc = 0xFFFFFFFF;
  for (final byte in data) {
    crc ^= byte;
    for (var i = 0; i < 8; i++) {
      crc = crc.isOdd ? crc >> 1 ^ 0xEDB88320 : crc >> 1;
    }
  }
  return crc ^ 0xFFFFFFFF;
}

const _webpChunks = {'VP8X', 'ICCP', 'ANIM', 'ANMF', 'ALPH', 'VP8 ', 'VP8L'};

Uint8List _webp(Uint8List bytes) {
  final end = 8 + _number(bytes, 4, 4, little: true);
  final kept = BytesBuilder();
  var orientation = 1;
  Uint8List? extended;
  var at = 12;
  while (at < end) {
    final type = String.fromCharCodes(bytes, at, at + 4);
    final length = _number(bytes, at + 4, 4, little: true);
    final next = at + 8 + length + length % 2;
    if (type == 'EXIF') {
      // Some writers repeat the name of the JPEG segment.
      final start = _is(bytes, at + 8, 'Exif') ? at + 14 : at + 8;
      orientation = _orientation(bytes, start);
    }
    if (_webpChunks.contains(type)) {
      final chunk = bytes.sublist(at, next);
      if (type == 'VP8X') extended = chunk;
      // The header is changed below, so it goes in by reference.
      kept.add(chunk);
    }
    at = next;
  }
  final body = kept.takeBytes();
  if (extended != null) {
    // The flags of the EXIF and XMP chunks, in the header that comes first.
    body[8] = body[8] & ~0x0C | (orientation == 1 ? 0 : 0x08);
  }
  final exif = extended == null || orientation == 1
      ? const <int>[]
      : [
          ...'EXIF'.codeUnits,
          ..._bytesOf(26, little: true),
          ..._onlyOrientation(orientation),
        ];
  return Uint8List.fromList([
    ...'RIFF'.codeUnits,
    ..._bytesOf(4 + body.length + exif.length, little: true),
    ...'WEBP'.codeUnits,
    ...body,
    ...exif,
  ]);
}

typedef _Box = ({String type, int data, int end});

/// The boxes between [at] and [end], as far as they can be read.
List<_Box> _boxes(Uint8List bytes, int at, int end) {
  final boxes = <_Box>[];
  while (at + 8 <= end) {
    var size = _number(bytes, at, 4);
    var header = 8;
    if (size == 1) {
      size = _number(bytes, at + 8, 8);
      header = 16;
    }
    if (size == 0) size = end - at;
    if (size < header || at + size > end) break;
    final type = String.fromCharCodes(bytes, at + 4, at + 8);
    boxes.add((type: type, data: at + header, end: at + size));
    at += size;
  }
  return boxes;
}

/// Offsets inside the file have to stay, so what is written about the picture
/// is blanked where it is. HEIC turns a picture without EXIF.
Uint8List _heic(Uint8List bytes) {
  final out = Uint8List.fromList(bytes);
  final top = _boxes(bytes, 0, bytes.length);
  final meta = top.where((box) => box.type == 'meta').firstOrNull;
  if (meta == null) return bytes;
  final inner = _boxes(bytes, meta.data + 4, meta.end);
  _Box? named(String type) =>
      inner.where((box) => box.type == type).firstOrNull;
  final info = named('iinf');
  final places = named('iloc');
  if (info == null || places == null) return bytes;
  final described = _describedItems(bytes, info);
  for (final (:id, :method, :start, :length) in _extents(bytes, places)) {
    final type = described[id];
    if (type == null || length == 0) continue;
    final at = switch (method) {
      0 => start,
      1 => named('idat')!.data + start,
      _ => throw const FormatException('Data in another item'),
    };
    final end = RangeError.checkValidRange(at, at + length, out.length);
    out.fillRange(at, end, type == 'mime' ? 0x20 : 0);
    // An empty EXIF block, so that readers find nothing wrong.
    const empty = [0, 0, 0, 0, 0x49, 0x49, 42, 0, 8, 0, 0, 0, 0, 0, 0, 0];
    if (type == 'Exif' && length >= empty.length) {
      out.setAll(at, empty);
    }
  }
  // Videos and vendor data, which can hold the place too.
  var known = 0;
  for (final box in top) {
    if (box.type == 'uuid' || box.type == 'mpvd') {
      out.fillRange(box.data, box.end, 0);
    }
    known = box.end;
  }
  out.fillRange(known, out.length, 0);
  return out;
}

/// The items that describe the picture, by their number.
Map<int, String> _describedItems(Uint8List bytes, _Box info) {
  final wide = bytes[info.data] == 0 ? 2 : 4;
  final items = <int, String>{};
  for (final entry in _boxes(bytes, info.data + 4 + wide, info.end)) {
    final version = bytes[entry.data];
    if (entry.type != 'infe' || version < 2) continue;
    final size = version == 2 ? 2 : 4;
    final id = _number(bytes, entry.data + 4, size);
    final at = entry.data + 4 + size + 2;
    final type = String.fromCharCodes(bytes, at, at + 4);
    if (const {'Exif', 'mime', 'uri '}.contains(type)) items[id] = type;
  }
  return items;
}

/// Where the data of each item is.
Iterable<({int id, int method, int start, int length})> _extents(
  Uint8List bytes,
  _Box places,
) sync* {
  var at = places.data;
  int read(int size) {
    final value = _number(bytes, at, size);
    at += size;
    return value;
  }

  final version = read(1);
  at += 3;
  final sizes = read(2);
  final offsetSize = sizes >> 12;
  final lengthSize = sizes >> 8 & 0xF;
  final baseSize = sizes >> 4 & 0xF;
  final indexSize = version == 0 ? 0 : sizes & 0xF;
  final wide = version < 2 ? 2 : 4;
  final count = read(wide);
  for (var i = 0; i < count; i++) {
    final id = read(wide);
    final method = version == 0 ? 0 : read(2) & 0xF;
    at += 2;
    final base = read(baseSize);
    final extents = read(2);
    for (var j = 0; j < extents; j++) {
      at += indexSize;
      final start = base + read(offsetSize);
      yield (id: id, method: method, start: start, length: read(lengthSize));
    }
  }
}
