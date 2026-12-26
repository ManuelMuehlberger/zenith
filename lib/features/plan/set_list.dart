import 'package:material_ui/material_ui.dart';

import '../../theme/zenith_tokens.dart';
import '../../ui/icons.dart';
import '../../ui/press.dart';

/// How high the list of single sets gets before it scrolls on its own.
const _listHeight = 296.0;

/// The room a row needs for its circle and two steppers beside each other.
const _rowWidth = 320.0;

typedef SetRow = ({Widget mark, Widget reps, Widget weight});

/// One row for each set: the circle that changes its kind, repetitions and
/// weight. Below them "Add a set", which a null [onAdd] disables. With large
/// text the sheet alone scrolls.
// policy: allow-public-api "Each set" of the exercise sheet
class SetList extends StatelessWidget {
  const SetList(this.sets, {required this.large, this.onAdd, super.key});
  final List<SetRow> sets;
  final bool large;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final stacked = large || box.maxWidth < _rowWidth;
      final rows = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [for (final set in sets) _row(set, stacked)],
      );
      final line = BoxDecoration(
        border: Border(top: BorderSide(color: context.z.line)),
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            decoration: line,
            child: large
                ? rows
                : ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: _listHeight),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: rows,
                    ),
                  ),
          ),
          Container(decoration: line, child: _add(context)),
        ],
      );
    },
  );

  Widget _row(SetRow set, bool stacked) => Semantics(
    container: true,
    explicitChildNodes: true,
    child: stacked
        ? Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                set.mark,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [set.reps, set.weight],
                  ),
                ),
              ],
            ),
          )
        : ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [set.mark, set.reps, set.weight],
            ),
          ),
  );

  Widget _add(BuildContext context) {
    final color = onAdd == null ? context.z.inkSoft : context.z.ink;
    return ZTap(
      label: 'Add a set',
      corner: ZSize.iconCorner,
      onTap: onAdd,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Row(
          spacing: 8,
          children: [
            SizedBox.square(
              dimension: ZSize.touch,
              child: Center(child: ZGlyph(ZIcon.add, size: 20, color: color)),
            ),
            Flexible(
              child: Text(
                'Add a set',
                style: ZText.name.copyWith(color: color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
