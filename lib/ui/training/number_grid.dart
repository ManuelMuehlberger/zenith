import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../press.dart';
import 'number_field.dart';

const _gridColumns = 5;

/// The height of a number of the grid with the gap below it.
const _rowGap = 8.0;
const _rowStride = smallFieldHeight + _rowGap;

/// The rows that show before the grid scrolls, as many as 15 numbers need.
const _gridRows = 3;

/// How much of the next row shows, so that it is seen that there is more. Less
/// than [_leastPeek] looks like a gap, more than [_mostPeek] like a whole row.
const _peek = 20.0;
const _leastPeek = 16.0;
const _mostPeek = 48.0;
const _fairPeek = 40.0;

/// The numbers from 1 to [count] in rows of five. More than three rows scroll,
/// opened where the chosen one shows. [noun] is `rep` or `level`.
// policy: allow-public-api the reps and levels of the workout and the plan
class ZNumberGrid extends StatefulWidget {
  const ZNumberGrid({
    required this.count,
    required this.chosen,
    required this.noun,
    required this.onPick,
    super.key,
  });
  final int count;
  final int chosen;
  final String noun;
  final ValueChanged<int> onPick;

  @override
  State<ZNumberGrid> createState() => _GridState();
}

class _GridState extends State<ZNumberGrid> {
  ScrollController? _scroll;

  int get _rows => (widget.count / _gridColumns).ceil();
  double get _height => _rows * _rowStride - _rowGap;

  /// The height in [room] that shows whole rows and a cut one.
  double _view(double room) {
    final most = min(room, _gridRows * _rowStride + _peek);
    if (_height <= most) return _height;
    final cut = most % _rowStride;
    if (cut >= _leastPeek && cut <= _mostPeek) return most;
    final less = most - cut + _fairPeek - (cut < _leastPeek ? _rowStride : 0);
    return less > _fairPeek ? less : most;
  }

  /// The first rows as they are, a later number in the middle.
  double _openAt(double view) {
    final row = ((widget.chosen - 1) ~/ _gridColumns).clamp(0, _rows - 1);
    final top = row * _rowStride;
    if (top + smallFieldHeight <= view) return 0;
    return (top + (smallFieldHeight - view) / 2).clamp(0, _height - view);
  }

  @override
  void dispose() {
    _scroll?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, room) {
      final view = _view(room.maxHeight);
      _scroll ??= ScrollController(initialScrollOffset: _openAt(view));
      return SizedBox(
        height: view,
        child: SingleChildScrollView(
          controller: _scroll,
          padding: const EdgeInsets.symmetric(horizontal: ZSize.margin),
          child: _numbers(),
        ),
      );
    },
  );

  Widget _numbers() => Column(
    spacing: _rowGap,
    children: [
      for (var row = 0; row < widget.count; row += _gridColumns)
        Row(
          spacing: _rowGap,
          children: [
            for (var n = row + 1; n <= row + _gridColumns; n++)
              Expanded(child: _cell(n)),
          ],
        ),
    ],
  );

  Widget _cell(int n) => _Cell(
    number: n,
    label: widget.noun == 'level' ? 'Level $n' : countText(n, widget.noun),
    selected: n == widget.chosen,
    onTap: () => widget.onPick(n),
  );
}

class _Cell extends StatelessWidget {
  const _Cell({
    required this.number,
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final int number;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    return ZTap(
      label: label,
      selected: selected,
      corner: ZSize.trainingCorner,
      onTap: onTap,
      child: Container(
        height: smallFieldHeight,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? z.accent : z.fill,
          borderRadius: const BorderRadius.all(
            Radius.circular(ZSize.trainingCorner),
          ),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            '$number',
            style: ZText.heading.copyWith(color: selected ? z.onAccent : z.ink),
          ),
        ),
      ),
    );
  }
}
