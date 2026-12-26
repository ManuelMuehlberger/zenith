import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../domain/dumbbells.dart';
import '../../domain/profile.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../controls.dart';
import '../icons.dart';
import '../press.dart';
import '../surfaces.dart';

/// The step of an odd size, and the heaviest one.
const _oddStep = .5;
const _mostOdd = 200.0;

/// The sizes of the gym over the workout. [onChanged] gets every change.
void showDumbbellSizesSheet(
  BuildContext context, {
  required Dumbbells dumbbells,
  required WeightUnit unit,
  required ValueChanged<Dumbbells> onChanged,
}) {
  var shown = dumbbells;
  unawaited(
    showZSheet<void>(
      context,
      title: 'Dumbbells in your gym',
      builder: (_) => StatefulBuilder(
        builder: (context, setState) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'The ruler stops only at these.',
              style: ZText.small.copyWith(color: context.z.inkSoft),
            ),
            const SizedBox(height: 12),
            DumbbellSizes(
              dumbbells: shown,
              unit: unit,
              onChanged: (next) {
                setState(() => shown = next);
                onChanged(next);
              },
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
      bottom: (sheet) =>
          ZButton('Done', onPressed: () => Navigator.of(sheet).pop()),
    ),
  );
}

/// The steps, the heaviest one and the odd sizes of the dumbbells of a gym.
class DumbbellSizes extends StatefulWidget {
  const DumbbellSizes({
    required this.dumbbells,
    required this.unit,
    required this.onChanged,
    super.key,
  });
  final Dumbbells dumbbells;
  final WeightUnit unit;
  final ValueChanged<Dumbbells> onChanged;

  @override
  State<DumbbellSizes> createState() => _DumbbellSizesState();
}

class _DumbbellSizesState extends State<DumbbellSizes> {
  /// The odd size to add.
  late var _next = widget.unit == WeightUnit.kg ? 28.5 : 27.5;

  Dumbbells get _all => widget.dumbbells;

  String _text(double size) => '${numberText(size)} ${widget.unit.name}';

  Widget _steps(
    String title,
    List<double> steps,
    double chosen,
    ValueChanged<double> onPick,
  ) => _Line(
    title: title,
    child: ZSegments(
      hug: true,
      labelPadding: 14,
      choices: [
        for (final step in steps) ZChoice(step, 'Every ${numberText(step)}'),
      ],
      selected: chosen,
      onChanged: onPick,
    ),
  );

  Widget _heaviest() {
    final (least, most, step) = Dumbbells.boundsOf(widget.unit);
    final heaviest = _all.heaviest;
    void change(double next) =>
        widget.onChanged(_all.copyWith(heaviest: next.clamp(least, most)));
    return _Line(
      title: 'Heaviest',
      child: ZStepper(
        value: _text(heaviest),
        valueWidth: 96,
        lessLabel: 'Lower heaviest dumbbell',
        moreLabel: 'Higher heaviest dumbbell',
        onLess: heaviest <= least ? null : () => change(heaviest - step),
        onMore: heaviest >= most ? null : () => change(heaviest + step),
      ),
    );
  }

  Widget _odd() => _Line(
    title: 'Other sizes',
    child: _all.own.isEmpty
        ? Text('None', style: ZText.small.copyWith(color: context.z.inkSoft))
        : Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final size in _all.own)
                _OddSize(
                  _text(size),
                  onRemove: () => widget.onChanged(_all.withoutOwn(size)),
                ),
            ],
          ),
  );

  Widget _add() {
    final there = _all.sizes(widget.unit).contains(_next);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 8,
        children: [
          ZStepper(
            value: _text(_next),
            valueWidth: 96,
            lessLabel: 'Lower other size',
            moreLabel: 'Higher other size',
            onLess: _next <= _oddStep
                ? null
                : () => setState(() => _next -= _oddStep),
            onMore: _next >= _mostOdd
                ? null
                : () => setState(() => _next += _oddStep),
          ),
          SizedBox(
            width: 104,
            child: ZButton(
              there ? 'Added' : 'Add',
              kind: ZButtonKind.second,
              onPressed: there
                  ? null
                  : () => widget.onChanged(_all.withOwn(_next)),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final turn = _text(Dumbbells.turnOf(widget.unit));
    final (low, high) = Dumbbells.stepsOf(widget.unit);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _steps(
          'Up to $turn',
          low,
          _all.low,
          (step) => widget.onChanged(_all.copyWith(low: step)),
        ),
        _steps(
          'Above $turn',
          high,
          _all.high,
          (step) => widget.onChanged(_all.copyWith(high: step)),
        ),
        _heaviest(),
        _odd(),
        _add(),
      ],
    );
  }
}

/// A setting with its control beside it, or below it when both are wide.
class _Line extends StatelessWidget {
  const _Line({required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 68),
    padding: const EdgeInsets.symmetric(vertical: 12),
    decoration: BoxDecoration(
      border: Border(top: BorderSide(color: context.z.line)),
    ),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 8,
      children: [
        Text(title, style: ZText.name),
        // Hugging controls would else take the whole line.
        IntrinsicWidth(child: child),
      ],
    ),
  );
}

/// An odd size. A tap removes it.
class _OddSize extends StatelessWidget {
  const _OddSize(this.text, {required this.onRemove});
  final String text;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    return ZTap(
      label: 'Remove $text',
      corner: ZSize.touch / 2,
      onTap: onRemove,
      child: Container(
        constraints: const BoxConstraints(minHeight: ZSize.touch),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: ShapeDecoration(
          color: z.fill,
          shape: const StadiumBorder(),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: [
            Flexible(child: Text(text, style: ZText.smallStrong)),
            ZGlyph(ZIcon.close, size: 16, color: z.inkSoft),
          ],
        ),
      ),
    );
  }
}
