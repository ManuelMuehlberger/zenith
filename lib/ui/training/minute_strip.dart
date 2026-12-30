import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/weight_step.dart';
import '../../domain/wording.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import 'picker_title.dart';
import 'step_motion.dart';

/// The longest time the strip goes to, in minutes.
const _most = 180;

const _height = 92.0;

/// From one minute to the next.
const _pitch = 74.0;

/// Numbers that roll sideways in a black capsule, one for each minute, with the
/// chosen one above an orange mark.
class ZMinuteStrip extends StatefulWidget {
  const ZMinuteStrip({
    required this.minutes,
    required this.onChanged,
    super.key,
  });
  final int minutes;
  final ValueChanged<int> onChanged;

  @override
  State<ZMinuteStrip> createState() => _ZMinuteStripState();
}

class _ZMinuteStripState extends State<ZMinuteStrip>
    with SingleTickerProviderStateMixin {
  /// The minute passing the mark while the strip rolls.
  final _rolling = ValueNotifier<double?>(null);
  final _digits = _Digits();
  late final _motion = StepMotion(
    vsync: this,
    scale: _scale,
    extent: _pitch,
    flickLimit: 30,
    onChanged: (value) => widget.onChanged(value.round()),
    onRolling: (value) {
      if (mounted) _rolling.value = value;
    },
  );

  /// A longer time from before stays as it is.
  StepScale get _scale => (
    value: max(1, widget.minutes).toDouble(),
    grid: const StepGrid(1),
    min: 1,
    max: max(_most, widget.minutes).toDouble(),
  );

  @override
  void didUpdateWidget(ZMinuteStrip old) {
    super.didUpdateWidget(old);
    _motion
      ..calm = ZMotion.calm(context)
      ..update(_scale);
  }

  @override
  void dispose() {
    _motion.dispose();
    _rolling.dispose();
    _digits.dispose();
    super.dispose();
  }

  Widget _strip(BuildContext context) => LayoutBuilder(
    builder: (context, room) => GestureDetector(
      behavior: HitTestBehavior.opaque,
      dragStartBehavior: DragStartBehavior.down,
      onHorizontalDragDown: (_) => _motion.touch(),
      onHorizontalDragStart: (_) => _motion.dragStart(),
      onHorizontalDragUpdate: (way) =>
          _motion.drag(-way.primaryDelta! / _pitch),
      onHorizontalDragEnd: (end) => _motion.release(-end.primaryVelocity!),
      onTapUp: (tap) {
        if (_motion.caught) return;
        final from = tap.localPosition.dx - room.maxWidth / 2;
        _motion.move((from / _pitch).round());
      },
      child: ClipRRect(
        borderRadius: const BorderRadius.all(Radius.circular(_height / 2)),
        child: RepaintBoundary(
          child: CustomPaint(
            size: const Size(double.infinity, _height),
            painter: _StripPainter(
              motion: _motion,
              digits: _digits
                ..make(
                  MediaQuery.textScalerOf(
                    context,
                  ).clamp(maxScaleFactor: 1.3).scale(44),
                  MediaQuery.devicePixelRatioOf(context),
                ),
              accent: context.z.accent,
            ),
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    _motion.calm = ZMotion.calm(context);
    final minutes = max(1, widget.minutes);
    final less = _motion.neighbour(-1)?.round();
    final more = _motion.neighbour(1)?.round();
    String said(int of) => countText(of, 'minute');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ValueListenableBuilder(
          valueListenable: _rolling,
          builder: (context, passing, _) => PickerTitle(
            'Time',
            hoursText(passing?.round() ?? widget.minutes),
          ),
        ),
        Semantics(
          container: true,
          slider: true,
          label: 'Time',
          value: said(minutes),
          increasedValue: more == null ? null : said(more),
          decreasedValue: less == null ? null : said(less),
          onIncrease: more == null ? null : () => _motion.move(1),
          onDecrease: less == null ? null : () => _motion.move(-1),
          excludeSemantics: true,
          child: _strip(context),
        ),
      ],
    );
  }
}

/// The ten digits as pictures. The numbers are made of them, so that they can
/// have any size while they roll without the engine drawing new letters.
class _Digits {
  (double, double)? _made;
  final images = <ui.Image>[];

  /// The size of each digit in the strip.
  final sizes = <Size>[];

  void make(double fontSize, double ratio) {
    if (_made == (fontSize, ratio)) return;
    dispose();
    _made = (fontSize, ratio);
    for (var digit = 0; digit < 10; digit++) {
      final painter = TextPainter(
        text: TextSpan(
          text: '$digit',
          style: ZText.number.copyWith(
            fontSize: fontSize,
            color: CardioPalette.stripNumber,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final recorder = ui.PictureRecorder();
      painter.paint(Canvas(recorder)..scale(ratio), Offset.zero);
      final picture = recorder.endRecording();
      images.add(
        picture.toImageSync(
          (painter.width * ratio).ceil(),
          (painter.height * ratio).ceil(),
        ),
      );
      sizes.add(painter.size);
      picture.dispose();
      painter.dispose();
    }
  }

  void dispose() {
    for (final image in images) {
      image.dispose();
    }
    images.clear();
    sizes.clear();
    _made = null;
  }
}

class _StripPainter extends CustomPainter {
  _StripPainter({
    required this.motion,
    required this.digits,
    required this.accent,
  }) : super(repaint: motion.position);

  final StepMotion motion;
  final _Digits digits;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = ui.Gradient.linear(
          bounds.centerLeft,
          bounds.centerRight,
          CardioPalette.strip,
          CardioPalette.stripStops,
        ),
    );
    final position = motion.position.value;
    final reach = size.width / 2 / _pitch + 1;
    final from = max(motion.first, position - reach).ceil();
    final to = min(motion.last, position + reach).floor();
    for (var slot = from; slot <= to; slot++) {
      final away = slot - position;
      _number(
        canvas,
        motion.valueAt(slot.toDouble()).round(),
        Offset(size.width / 2 + away * _pitch, size.height / 2),
        scale: 1 - min(.45, away.abs() * .18),
        shown: max(.12, 1 - away.abs() * .34),
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        Rect.fromLTWH(size.width / 2 - 16, size.height - 6, 32, 6),
        topLeft: const Radius.circular(4),
        topRight: const Radius.circular(4),
      ),
      Paint()..color = accent,
    );
  }

  void _number(
    Canvas canvas,
    int number,
    Offset middle, {
    required double scale,
    required double shown,
  }) {
    final places = [for (final digit in '$number'.split('')) int.parse(digit)];
    final wide = places.fold(0.0, (sum, d) => sum + digits.sizes[d].width);
    final paint = Paint()
      ..color = CardioPalette.stripNumber.withValues(alpha: shown)
      ..filterQuality = FilterQuality.medium;
    var left = middle.dx - wide * scale / 2;
    for (final digit in places) {
      final image = digits.images[digit];
      final size = digits.sizes[digit] * scale;
      canvas.drawImageRect(
        image,
        Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
        Offset(left, middle.dy - size.height / 2) & size,
        paint,
      );
      left += size.width;
    }
  }

  @override
  bool shouldRepaint(_StripPainter old) => true;
}
