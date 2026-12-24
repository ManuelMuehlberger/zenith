import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/insights.dart';
import '../../domain/profile.dart';
import '../../domain/wording.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/press.dart';
import 'sun_layout.dart';
import 'sun_names.dart';
import 'sun_painter.dart';

/// Everything since the first workout as one picture: a sun of all workouts
/// and a mountain of the weight they lifted. A touch or a drag picks a month,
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
    final layout = SunLayout(_report, width);
    _names = layerNames(layout, scaler);
    _scaler = scaler;
    return _layout = layout;
  }

  void _pick(int? index) {
    if (index == _picked) return;
    HapticFeedback.lightImpact();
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

  /// The big number and the line below it, of all or of one period.
  (String, String) _words(int? index) {
    final count = index == null
        ? _report.workouts
        : _report.periods[index].workouts;
    final workouts = countText(count, 'workout');
    final since = _report.first == null
        ? ''
        : 'since ${monthName(_report.first!)} ${_report.first!.year}';
    if (index == null) {
      return _report.weighted
          ? (_weight(_report.kg), 'lifted in $workouts $since')
          : (workouts, since);
    }
    final name = _periodName(index);
    final into = _report.unit!.months == 3 ? ', ' : ' in ';
    return _report.weighted
        ? ('+${_weight(_report.periods[index].kg)}', '$workouts$into$name')
        : (workouts, into == ', ' ? name : 'in $name');
  }

  @override
  Widget build(BuildContext context) {
    final (big, small) = _words(_picked);
    return ClipRRect(
      borderRadius: const BorderRadius.all(Radius.circular(ZSize.cardCorner)),
      child: ColoredBox(
        color: SunPalette.layers.first,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [_picture(), _numbers(big, small)],
        ),
      ),
    );
  }

  /// Said by the picture, which is the control.
  Widget _numbers(String big, String small) => ExcludeSemantics(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(
        ZSize.cardPadding,
        25,
        ZSize.cardPadding,
        ZSize.cardPadding,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              big,
              style: ZText.total.copyWith(
                color: SunPalette.light,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
              textScaler: MediaQuery.textScalerOf(
                context,
              ).clamp(maxScaleFactor: 1.3),
            ),
          ),
          Text(small, style: ZText.small.copyWith(color: SunPalette.light)),
        ],
      ),
    ),
  );

  Widget _picture() => LayoutBuilder(
    builder: (context, box) {
      final scaler = MediaQuery.textScalerOf(context);
      final layout = _laidOut(box.maxWidth, scaler);
      final drawing = RepaintBoundary(
        child: CustomPaint(
          size: Size(layout.width, layout.height),
          painter: SunPainter(layout: layout, names: _names, picked: _picked),
        ),
      );
      if (_report.first == null) return drawing;
      return _control(drawing);
    },
  );

  Widget _control(Widget drawing) {
    final count = _report.periods.length;
    String say(int? index) {
      final (big, small) = _words(index);
      return '$big $small';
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
                ? ZFocusRing(context.z.ink, ZSize.cardCorner)
                : null,
            child: drawing,
          ),
        ),
      ),
    );
  }
}
