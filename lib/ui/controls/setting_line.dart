part of '../controls.dart';

/// A setting with its control beside it, or below it when both are wide.
class ZSettingLine extends StatelessWidget {
  const ZSettingLine({
    required this.title,
    required this.child,
    this.line = true,
    super.key,
  });
  final String title;
  final Widget child;

  /// A divider above, under what comes before in the same card.
  final bool line;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 68),
    padding: const EdgeInsets.symmetric(vertical: 12),
    decoration: line
        ? BoxDecoration(
            border: Border(top: BorderSide(color: context.z.line)),
          )
        : null,
    child: SizedBox(
      width: double.infinity,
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
    ),
  );
}
