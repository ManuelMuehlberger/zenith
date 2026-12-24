import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// Where the own cover pictures lie, for every cover below.
// policy: allow-public-api set once by the app.
class CoverFolder extends InheritedWidget {
  const CoverFolder({required this.folderOf, required super.child, super.key});

  /// Asked when a cover is built, as the folder is known with the first one.
  final String? Function() folderOf;

  /// The file of the picture [name], null without a name or a folder.
  static String? pathOf(BuildContext context, String? name) {
    if (name == null) return null;
    final folder = context
        .dependOnInheritedWidgetOfExactType<CoverFolder>()
        ?.folderOf();
    return folder == null ? null : '$folder/$name';
  }

  @override
  bool updateShouldNotify(CoverFolder oldWidget) => false;
}

/// The picture at [path], decoded so that its shorter side has [pixels] at
/// most, which is what a square of that size shows of it.
// policy: allow-public-api part of the cover component.
@immutable
class CoverPhoto extends ImageProvider<CoverPhoto> {
  const CoverPhoto(this.path, {required this.pixels});
  final String path;
  final int pixels;

  @override
  Future<CoverPhoto> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(CoverPhoto key, ImageDecoderCallback decode) =>
      MultiFrameImageStreamCompleter(codec: _decode(decode), scale: 1);

  /// The picture for something that is not a widget.
  Future<ui.Codec> decode() => _decode(ui.instantiateImageCodecWithSize);

  Future<ui.Codec> _decode(ImageDecoderCallback decode) async => decode(
    await ui.ImmutableBuffer.fromFilePath(path),
    getTargetSize: (width, height) => width < height
        ? ui.TargetImageSize(width: width < pixels ? width : pixels)
        : ui.TargetImageSize(height: height < pixels ? height : pixels),
  );

  @override
  bool operator ==(Object other) =>
      other is CoverPhoto && other.path == path && other.pixels == pixels;

  @override
  int get hashCode => Object.hash(path, pixels);
}

/// Builds with the decoded picture at [path]. Without a path, and for a file
/// that is missing or broken, [isMissing] is true.
// policy: allow-public-api part of the cover component.
class CoverPhotoBuilder extends StatefulWidget {
  const CoverPhotoBuilder({
    required this.path,
    required this.pixels,
    required this.builder,
    super.key,
  });
  final String? path;
  final int pixels;
  final Widget Function(BuildContext context, ui.Image? image, bool isMissing)
  builder;

  @override
  State<CoverPhotoBuilder> createState() => _CoverPhotoBuilderState();
}

class _CoverPhotoBuilderState extends State<CoverPhotoBuilder> {
  ImageStream? _stream;
  ImageInfo? _info;
  var _failed = false;
  late final _listener = ImageStreamListener(
    (info, _) => setState(() {
      _info?.dispose();
      _info = info;
    }),
    onError: (_, _) => setState(() => _failed = true),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolve();
  }

  @override
  void didUpdateWidget(CoverPhotoBuilder old) {
    super.didUpdateWidget(old);
    if (old.path != widget.path) {
      _info?.dispose();
      _info = null;
    }
    if (old.path != widget.path || old.pixels != widget.pixels) _resolve();
  }

  void _resolve() {
    final path = widget.path;
    final stream = path == null
        ? null
        : CoverPhoto(
            path,
            pixels: widget.pixels,
          ).resolve(ImageConfiguration.empty);
    if (stream?.key == _stream?.key) return;
    _stream?.removeListener(_listener);
    _failed = false;
    _stream = stream;
    stream?.addListener(_listener);
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    _info?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, _info?.image, widget.path == null || _failed);
}

/// Paints the middle square of [image] into the square of 100. [shown] of it,
/// from the bottom, is uncovered, the rest is faint.
// policy: allow-public-api part of the cover component.
void paintCoverPhoto(Canvas canvas, ui.Image image, {double shown = 1}) {
  final side = image.width < image.height ? image.width : image.height;
  final source = Rect.fromCenter(
    center: Offset(image.width / 2, image.height / 2),
    width: side.toDouble(),
    height: side.toDouble(),
  );
  const square = Rect.fromLTWH(0, 0, 100, 100);
  final hidden = 100 * (1 - shown.clamp(0.0, 1.0));
  void part(Rect area, double opacity) {
    canvas
      ..save()
      ..clipRect(area)
      ..drawImageRect(
        image,
        source,
        square,
        Paint()
          ..filterQuality = FilterQuality.medium
          ..color = Color.fromRGBO(0, 0, 0, opacity),
      )
      ..restore();
  }

  if (hidden > 0) part(Rect.fromLTRB(0, 0, 100, hidden), 0.25);
  if (hidden < 100) part(Rect.fromLTRB(0, hidden, 100, 100), 1);
}
