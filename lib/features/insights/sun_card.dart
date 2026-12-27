import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/insights.dart';
import '../../domain/profile.dart';
import '../../domain/wording.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/haptics.dart';
import '../../ui/press.dart';
import 'sun_layout.dart';
import 'sun_names.dart';
import 'sun_painter.dart';

/// Everything since the first workout as one picture: a sun of all workouts
/// that rises behind a mountain of the weight they lifted. A touch or a drag picks a month,
/// quarter or year in both.
class SunCard extends StatefulWidget {
  const SunCard({required this.report, required this.unit, super.key});
  final LifetimeReport report;
  final WeightUnit unit;

  @override
  State<SunCard> createState() => _SunCardState();
}

class _Step extends Intent {
  const _Step(this.by);

  /// Zero takes the choice away.
  final int by;
}

class _SunCardState extends State<SunCard> {
  int? _picked;
  var _focused = false;

  /// Whether the running drag began on the sun, so it stays on the rings.
  var _onSun = false;

  SunLayout? _layout;
  List<LayerName> _names = const [];
  TextScaler? _scaler;

  LifetimeReport get _report => widget.report;

  @override
  void didUpdateWidget(SunCard old) {
    super.didUpdateWidget(old);
    if (old.report == widget.report) return;
    _picked = null;
    _layout = null;
  }

  SunLayout _laidOut(double width, TextScaler scaler) {
    final known = _layout;
    if (known != null && known.width == width && scaler == _scaler) {
      return known;
    }
    final layout = SunLayout(_report, width, extra: _extra(width, scaler));
    _names = layerNames(layout, scaler);
    _scaler = scaler;
    return _layout = layout;
  }

  void _pick(int? index) {
    if (index == _picked) return;
    Haptics.lightImpact();
    setState(() => _picked = index);
  }

  /// The period under a touch, null in the empty sky.
  int? _at(Offset at) {
    final layout = _layout!;
    if (_onSun) return layout.ringAt(at);
    return layout.inSky(at) ? null : layout.periodAt(at.dx);
  }

  void _tap(Offset at) {
    _onSun = _layout!.onSun(at);
    final index = _at(at);
    _pick(index == _picked ? null : index);
  }

  void _start(Offset at) {
    _onSun = _layout!.onSun(at);
    _pick(_at(at));
  }

  int get _current => _picked ?? _report.periods.length - 1;

  void _step(int by) {
    if (by == 0) return _pick(null);
    _pick((_current + by).clamp(0, _report.periods.length - 1));
  }

  String _periodName(int index) {
    final period = _report.periods[index];
    return periodText(period.from, period.to, _report.unit!);
  }

  String _weight(double kg) =>
      '${numberText(weightIn(kg, widget.unit).round())} ${widget.unit.name}';

  /// The big number and the lines below it, of all or of one period.
  (String, List<String>) _words(int? index) {
    final first = _report.first;
    final workouts = countText(
      index == null ? _report.workouts : _report.periods[index].workouts,
      'workout',
    );
    if (first == null) return (workouts, const []);
    final when = index == null
        ? 'since ${monthName(first)} ${first.year}'
        : _report.unit!.months == 3
        ? _periodName(index)
        : 'in ${_periodName(index)}';
    if (!_report.weighted) return (workouts, [when]);
    return (
      index == null
          ? _weight(_report.kg)
          : '+${_weight(_report.periods[index].kg)}',
      [workouts, when],
    );
  }

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: const BorderRadius.all(Radius.circular(ZSize.cardCorner)),
    // Else the layers below shine through at the round corners.
    clipBehavior: Clip.antiAliasWithSaveLayer,
    child: LayoutBuilder(
      builder: (context, box) {
        final scaler = MediaQuery.textScalerOf(context);
        final layout = _laidOut(box.maxWidth, scaler);
        return Stack(
          children: [
            _picture(layout),
            Positioned(
              left: ZSize.cardPadding,
              right: ZSize.cardPadding,
              top: _top,
              child: _numbers(scaler),
            ),
          ],
        );
      },
    ),
  );

  static const _top = 16.0;
  static const _gap = 4.0;
  static final _big = ZText.total.copyWith(
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  static TextScaler _bigScaler(TextScaler scaler) =>
      scaler.clamp(maxScaleFactor: 1.3);

  /// How much higher the card is so that the words stay above the mountain.
  double _extra(double width, TextScaler scaler) {
    double height(TextStyle style, TextScaler scaler) {
      final painter = TextPainter(
        text: TextSpan(
          text: '0',
          style: DefaultTextStyle.of(context).style.merge(style),
        ),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
      final height = painter.height;
      painter.dispose();
      return height;
    }

    final words =
        height(_big, _bigScaler(scaler)) + 2 * height(ZText.small, scaler);
    return max(0, _top + words + _gap + 10 - SunLayout.sky(width));
  }

  /// Said by the picture, which is the control. Each line keeps to one line,
  /// so that the card is as high for every period.
  Widget _numbers(TextScaler scaler) {
    final (big, lines) = _words(_picked);
    Widget line(String text, TextStyle style, TextScaler scaler) => FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerRight,
      child: Text(
        text,
        style: style.copyWith(color: context.z.onPeach),
        textScaler: scaler,
        maxLines: 1,
      ),
    );
    return IgnorePointer(
      child: ExcludeSemantics(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            line(big, _big, _bigScaler(scaler)),
            const SizedBox(height: _gap),
            for (final text in lines) line(text, ZText.small, scaler),
          ],
        ),
      ),
    );
  }

  Widget _picture(SunLayout layout) {
    final drawing = RepaintBoundary(
      child: CustomPaint(
        size: Size(layout.width, layout.height),
        painter: SunPainter(
          layout: layout,
          names: _names,
          tones: context.art.sun,
          picked: _picked,
        ),
      ),
    );
    return _report.first == null ? drawing : _control(drawing);
  }

  Widget _control(Widget drawing) {
    final count = _report.periods.length;
    String say(int? index) {
      final (big, lines) = _words(index);
      final lifted = index == null && lines.length > 1 ? ' lifted in' : '';
      final between = index != null && _report.unit!.months == 3 ? ', ' : ' ';
      return '$big$lifted ${lines.join(between)}';
    }

    final current = _current;
    return Semantics(
      container: true,
      label: say(null),
      value: _picked == null ? _periodName(current) : say(_picked),
      increasedValue: say((current + 1).clamp(0, count - 1)),
      decreasedValue: say((current - 1).clamp(0, count - 1)),
      onIncrease: current >= count - 1 ? null : () => _step(1),
      onDecrease: current <= 0 ? null : () => _step(-1),
      child: FocusableActionDetector(
        shortcuts: const {
          SingleActivator(LogicalKeyboardKey.arrowRight): _Step(1),
          SingleActivator(LogicalKeyboardKey.arrowLeft): _Step(-1),
          SingleActivator(LogicalKeyboardKey.escape): _Step(0),
        },
        actions: {
          _Step: CallbackAction<_Step>(
            onInvoke: (step) {
              _step(step.by);
              return null;
            },
          ),
        },
        onShowFocusHighlight: (focused) => setState(() => _focused = focused),
        // Only sideways drags, the page keeps the vertical ones.
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          dragStartBehavior: DragStartBehavior.down,
          onTapUp: (tap) => _tap(tap.localPosition),
          onHorizontalDragStart: (drag) => _start(drag.localPosition),
          onHorizontalDragUpdate: (drag) => _pick(_at(drag.localPosition)),
          child: CustomPaint(
            foregroundPainter: _focused
                ? ZFocusRing(context.z.onPeach, ZSize.cardCorner)
                : null,
            child: drawing,
          ),
        ),
      ),
    );
  }
}
