import 'package:material_ui/material_ui.dart';

import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/icons.dart';
import '../../ui/press.dart';

/// A row of 52 with a detail, a value in a column of its own and an arrow. With
/// [chosen] it starts with the mark of its line in the chart, which the rows of
/// `lib/ui/` cannot do.
class LiftRow extends StatelessWidget {
  const LiftRow({
    required this.name,
    required this.detail,
    required this.value,
    required this.onTap,
    this.valueWidth = 58,
    this.chosen,
    this.arrow = true,
    this.line = true,
    super.key,
  });
  final String name;
  final String detail;
  final String value;
  final VoidCallback onTap;
  final double valueWidth;

  /// Null without a mark.
  final bool? chosen;

  /// Its room stays, so that the values of all rows line up.
  final bool arrow;

  /// A line above.
  final bool line;

  static const double _arrow = 18;
  static const double _beforeArrow = 6;

  /// The arrow reaches this far past the lines and the text above the rows.
  static const double overhang = 6;

  @override
  Widget build(BuildContext context) {
    // From 130% text on, the numbers move below the name (TY7).
    final stacked = MediaQuery.textScalerOf(context).scale(100) >= 130;
    return ZTap(
      label: [name, detail, value].where((text) => text.isNotEmpty).join(', '),
      selected: chosen,
      onTap: onTap,
      corner: ZSize.iconCorner,
      child: Stack(
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: ZSize.row),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  if (chosen != null) _mark(context),
                  Expanded(child: _texts(context, stacked)),
                  if (!stacked) ..._numbers(context),
                  const SizedBox(width: _beforeArrow),
                  SizedBox(
                    width: _arrow,
                    child: arrow
                        ? ZGlyph(
                            ZIcon.next,
                            size: _arrow,
                            color: context.z.inkSoft,
                          )
                        : null,
                  ),
                ],
              ),
            ),
          ),
          if (line)
            Positioned(
              top: 0,
              left: 0,
              right: overhang,
              height: 1,
              child: ColoredBox(color: context.z.line),
            ),
        ],
      ),
    );
  }

  Widget _mark(BuildContext context) => Container(
    width: 4,
    height: 24,
    margin: const EdgeInsets.only(right: 10),
    decoration: BoxDecoration(
      color: chosen! ? context.z.accent : ChartPalette.usual,
      borderRadius: const BorderRadius.all(Radius.circular(2)),
    ),
  );

  Widget _texts(BuildContext context, bool stacked) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        name,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: ZText.name.copyWith(color: context.z.ink),
      ),
      if (stacked)
        Wrap(
          spacing: 12,
          children: [_detail(context), if (value.isNotEmpty) _value(context)],
        ),
    ],
  );

  List<Widget> _numbers(BuildContext context) => [
    _detail(context),
    ConstrainedBox(
      constraints: BoxConstraints(minWidth: valueWidth),
      child: Align(
        alignment: Alignment.centerRight,
        widthFactor: 1,
        heightFactor: 1,
        child: _value(context),
      ),
    ),
  ];

  Widget _detail(BuildContext context) =>
      Text(detail, style: ZText.small.copyWith(color: context.z.inkSoft));

  Widget _value(BuildContext context) => Text(
    value,
    style: ZText.label.copyWith(
      color: context.z.ink,
      fontFeatures: const [FontFeature.tabularFigures()],
    ),
  );
}
