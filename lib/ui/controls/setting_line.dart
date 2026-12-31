part of '../controls.dart';

/// A setting with its control beside it, or below it when both are wide.
class ZSettingLine extends StatelessWidget {
  const ZSettingLine({
    required this.title,
    required this.child,
    this.line = true,
    this.beside,
    super.key,
  });
  final String title;
  final Widget child;

  /// A divider above, under what comes before in the same card.
  final bool line;

  /// The width of [child], for a title that breaks into lines to stay beside it,
  /// as long as none of its words has to.
  final double? beside;

  Widget _title(BuildContext context, double width) {
    final text = Text(title, style: ZText.name);
    final taken = beside;
    if (taken == null) return text;
    final painter = TextPainter(
      text: TextSpan(
        text: title,
        style: DefaultTextStyle.of(context).style.merge(ZText.name),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final word = painter.minIntrinsicWidth;
    painter.dispose();
    final room = width - taken - 12;
    if (room < word) return text;
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: room),
      child: text,
    );
  }

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 68),
    padding: const EdgeInsets.symmetric(vertical: 12),
    decoration: line
        ? BoxDecoration(
            border: Border(top: BorderSide(color: context.z.line)),
          )
        : null,
    child: LayoutBuilder(
      builder: (context, box) => SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 8,
          children: [
            _title(context, box.maxWidth),
            // Hugging controls would else take the whole line.
            IntrinsicWidth(child: child),
          ],
        ),
      ),
    ),
  );
}
