import 'package:material_ui/material_ui.dart';

import '../theme/zenith_tokens.dart';
import 'icons.dart';
import 'press.dart';
import 'text_scale.dart';

/// A row of 52 with a detail, a value in a column of its own and an arrow. A
/// [highlighted] one lies on peach.
// policy: allow-public-api rows of the strength page and of an exercise
class LiftRow extends StatelessWidget {
  const LiftRow({
    required this.name,
    required this.detail,
    required this.value,
    required this.onTap,
    this.valueWidth = 58,
    this.highlighted,
    this.arrow = true,
    this.line = true,
    this.spoken,
    super.key,
  });
  final String name;
  final String detail;
  final String value;

  /// What a screen reader says in place of [value], where that is too short.
  final String? spoken;
  final VoidCallback onTap;
  final double valueWidth;

  /// Null for a row that cannot be chosen.
  final bool? highlighted;

  final bool arrow;

  /// A line above.
  final bool line;

  static const double _arrow = 18;
  static const double _beforeArrow = 6;
  static const double _between = 12;

  /// How far the peach of a chosen row reaches past its text.
  static const double _bleed = 12;

  /// The arrow reaches this far past the lines and the text above the rows.
  static const double overhang = 6;

  @override
  Widget build(BuildContext context) {
    // From 130% text on, the numbers move below the name (TY7).
    final stacked = hasLargeText(context);
    return ZTap(
      label: [
        name,
        detail,
        spoken ?? value,
      ].where((text) => text.isNotEmpty).join(', '),
      selected: highlighted,
      onTap: onTap,
      corner: ZSize.iconCorner,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          if (highlighted ?? false)
            Positioned(
              top: 0,
              bottom: 0,
              left: -_bleed,
              right: -_bleed,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: context.z.peach,
                  borderRadius: const BorderRadius.all(
                    Radius.circular(ZSize.trainingCorner),
                  ),
                ),
              ),
            ),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: ZSize.row),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Expanded(child: _texts(context, stacked)),
                  if (!stacked) ..._numbers(context),
                  if (arrow) ...[
                    const SizedBox(width: _beforeArrow),
                    ZGlyph(ZIcon.next, size: _arrow, color: context.z.inkSoft),
                  ],
                ],
              ),
            ),
          ),
          if (line)
            Positioned(
              top: 0,
              left: 0,
              right: arrow ? overhang : 0,
              height: 1,
              child: ColoredBox(color: context.z.line),
            ),
        ],
      ),
    );
  }

  Color _ink(BuildContext context) =>
      highlighted ?? false ? context.z.onPeach : context.z.ink;

  Widget _texts(BuildContext context, bool stacked) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        name,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: ZText.name.copyWith(color: _ink(context)),
      ),
      if (stacked)
        Wrap(
          spacing: _between,
          children: [
            if (detail.isNotEmpty) _detail(context),
            if (value.isNotEmpty) _value(context),
          ],
        ),
    ],
  );

  List<Widget> _numbers(BuildContext context) => [
    const SizedBox(width: _between),
    _detail(context),
    const SizedBox(width: _between),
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
      color: _ink(context),
      fontFeatures: const [FontFeature.tabularFigures()],
    ),
  );
}
