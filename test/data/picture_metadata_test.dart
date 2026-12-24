import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/data/picture_metadata.dart';

import '../helpers/pictures.dart';

List<int> bytes(String text) => latin1.encode(text);
List<int> big(int value, [int size = 4]) => [
  for (var i = size - 1; i >= 0; i--) value >> (8 * i) & 0xFF,
];
List<int> little(int value) => big(value).reversed.toList();

/// The width and height the app shows.
Future<(int, int)> shownSize(Uint8List picture) async {
  final codec = await ui.instantiateImageCodec(picture);
  final image = (await codec.getNextFrame()).image;
  return (image.width, image.height);
}

List<int> segment(int marker, List<int> data) => [
  0xFF, marker, ...big(data.length + 2, 2), ...data, //
];

List<int> chunk(String type, List<int> data) => [
  ...big(data.length), ...bytes(type), ...data, 0, 0, 0, 0, //
];

List<int> part(String type, List<int> data) => [
  ...bytes(type), ...little(data.length), ...data, //
  if (data.length.isOdd) 0,
];

Uint8List webp(List<List<int>> parts) {
  final body = [for (final p in parts) ...p];
  return Uint8List.fromList([
    ...bytes('RIFF'), ...little(body.length + 4), ...bytes('WEBP'), ...body, //
  ]);
}

List<int> box(String type, List<int> data) => [
  ...big(data.length + 8), ...bytes(type), ...data, //
];

/// A HEIC with an EXIF and an XMP item, both outside the meta box, a video
/// after it and data of the maker at the end.
Uint8List heic({int method = 0}) {
  final exif = [...big(0), ...exifBlock(6)];
  final xmp = bytes('<x:xmpmeta>SPYCAM</x:xmpmeta>');
  List<int> item(int id, String type, [String more = '']) => box('infe', [
    2,
    0,
    0,
    0,
    ...big(id, 2),
    0,
    0,
    ...bytes('$type\u0000$more'),
  ]);
  List<int> place(int id, int offset, int length) => [
    ...big(id, 2), ...big(method, 2), 0, 0, ...big(1, 2), //
    ...big(offset), ...big(length),
  ];
  List<int> meta(int offset) => box('meta', [
    0, 0, 0, 0, //
    ...box('iinf', [
      0, 0, 0, 0, ...big(3, 2), //
      ...item(1, 'hvc1'),
      ...item(2, 'Exif'),
      ...item(3, 'mime', 'application/rdf+xml\u0000'),
    ]),
    ...box('iloc', [
      1, 0, 0, 0, 0x44, 0x00, ...big(3, 2), //
      ...place(1, offset, 6),
      ...place(2, offset + 6, exif.length),
      ...place(3, offset + 6 + exif.length, xmp.length),
    ]),
    if (method == 1) ...box('idat', [...bytes('PIXELS'), ...exif, ...xmp]),
  ]);
  final ftyp = box('ftyp', bytes('heic'));
  final start = method == 1 ? 0 : ftyp.length + meta(0).length + 8;
  return Uint8List.fromList([
    ...ftyp,
    ...meta(start),
    if (method == 0) ...box('mdat', [...bytes('PIXELS'), ...exif, ...xmp]),
    ...box('mpvd', bytes('SPYCAM video')),
    ...bytes('SPYCAM trailer'),
  ]);
}

void main() {
  test('a JPEG loses the place and keeps how it is turned', () async {
    final taken = jpegWithPlace(
      after: [...smallJpeg.sublist(0, 2), ...bytes('SPYCAM')],
    );
    expect(tellsThePlace(taken), isTrue);

    final clean = withoutMetadata(taken);

    expect(tellsThePlace(clean), isFalse);
    expect(latin1.decode(clean), isNot(contains('Photoshop')));
    expect(clean.sublist(clean.length - 2), [0xFF, 0xD9]);
    // Turned by a quarter, as before.
    expect(await shownSize(clean), (4, 8));
    expect(await shownSize(taken), (4, 8));
    expect(withoutMetadata(clean), same(clean));
  });

  test('a JPEG that is not turned gets no EXIF at all', () async {
    final clean = withoutMetadata(jpegWithPlace(orientation: 1));

    expect(latin1.decode(clean), isNot(contains('Exif')));
    expect(await shownSize(clean), (8, 4));
  });

  test('a JPEG keeps what colours need and drops the rest', () {
    final image = [
      ...segment(0xDA, [1]),
      9,
      0xFF,
      0,
      0xFF,
      0xD0,
      9,
    ];
    Uint8List jpeg(List<List<int>> segments) => Uint8List.fromList([
      0xFF, 0xD8, for (final s in segments) ...s, ...image, 0xFF, 0xD9, //
    ]);
    final kept = [
      segment(0xE0, bytes('JFIF\u0000')),
      segment(0xE2, bytes('ICC_PROFILE\u0000colours')),
      segment(0xEE, bytes('Adobe')),
      segment(0xDB, [1, 2]),
    ];
    final picture = jpeg([
      ...kept,
      segment(0xE1, bytes('http://ns.adobe.com/xap/1.0/\u0000SPYCAM')),
      segment(0xE2, bytes('MPF\u0000SPYCAM')),
      segment(0xED, bytes('SPYCAM')),
      segment(0xFE, bytes('SPYCAM')),
    ]);

    expect(withoutMetadata(picture), jpeg(kept));
  });

  test('a PNG loses its texts and keeps how it is turned', () {
    final signature = [0x89, ...bytes('PNG\r\n'), 0x1A, 0x0A];
    final image = [
      chunk('IHDR', [1]),
      chunk('IDAT', [2]),
      chunk('IEND', []),
    ];
    Uint8List png(Iterable<List<int>> chunks, [List<int> after = const []]) =>
        Uint8List.fromList([
          ...signature, for (final c in chunks) ...c, ...after, //
        ]);

    final clean = withoutMetadata(
      png([
        image[0],
        chunk('eXIf', exifBlock(8)),
        chunk('tEXt', bytes('SPYCAM')),
        chunk('tIME', [1]),
        image[1],
        image[2],
      ], bytes('SPYCAM')),
    );

    expect(tellsThePlace(clean), isFalse);
    expect(latin1.decode(clean), isNot(contains('tIME')));
    expect(latin1.decode(clean), contains('eXIf'));
    expect(
      clean.indexOf('e'.codeUnitAt(0)),
      lessThan(latin1.decode(clean).indexOf('IDAT')),
    );
    expect(withoutMetadata(clean), same(clean));
    final plain = png(image);
    expect(withoutMetadata(plain), same(plain));
  });

  test('a WebP loses EXIF and XMP and keeps how it is turned', () {
    final header = part('VP8X', [0x2C, 0, 0, 0, 0, 0, 0, 0, 0, 0]);
    final image = part('VP8 ', [1, 2, 3]);
    for (final prefix in ['', 'Exif\u0000\u0000']) {
      final clean = withoutMetadata(
        webp([
          header,
          image,
          part('EXIF', [...bytes(prefix), ...exifBlock(3)]),
          part('XMP ', bytes('SPYCAM')),
        ]),
      );

      expect(tellsThePlace(clean), isFalse);
      expect(latin1.decode(clean), contains('EXIF'));
      // The colour profile and the EXIF that says how to turn it.
      expect(clean[20], 0x28);
      expect(clean.sublist(4, 8), little(clean.length - 8));
      expect(withoutMetadata(clean), same(clean));
    }

    final straight = withoutMetadata(
      webp([header, image, part('EXIF', exifBlock(1))]),
    );
    expect(latin1.decode(straight), isNot(contains('EXIF')));
    expect(straight[20], 0x20);
    final plain = webp([image]);
    expect(withoutMetadata(plain), same(plain));
  });

  for (final method in [0, 1]) {
    test('a HEIC is blanked where the place is, method $method', () {
      final taken = heic(method: method);

      final clean = withoutMetadata(taken);

      expect(tellsThePlace(clean), isFalse);
      // Nothing moves, or the file could not be read.
      expect(clean, hasLength(taken.length));
      expect(latin1.decode(clean), contains('PIXELS'));
      expect(withoutMetadata(clean), same(clean));
    });
  }

  test('a file that cannot be read to its end stays as it is', () {
    for (final other in [
      <int>[],
      [1, 2, 3],
      bytes('GIF89a SPYCAM'),
      jpegWithPlace().sublist(0, 20),
      [0xFF, 0xD8, 0xFF, 0xE0, 0, 2, 7, 7],
      heic().sublist(0, 30),
      webp([
        part('VP8 ', [1]),
      ]).sublist(0, 14),
    ]) {
      final picture = Uint8List.fromList(other);
      expect(withoutMetadata(picture), same(picture), reason: '$other');
    }
  });
}
