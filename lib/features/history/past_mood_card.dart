import 'package:material_ui/material_ui.dart';

import '../../theme/zenith_tokens.dart';
import '../../ui/icons.dart';
import '../../ui/press.dart';
import '../../ui/surfaces.dart';
import 'history_texts.dart';

/// Mood and note of a past workout, or the question when there are none.
class PastMoodCard extends StatelessWidget {
  const PastMoodCard({
    required this.mood,
    required this.note,
    required this.onTap,
    super.key,
  });
  final int? mood;
  final String note;
  final VoidCallback onTap;

  bool get _empty => mood == null && note.isEmpty;

  String get _title => mood != null ? moodWords[mood! - 1] : 'Note';

  @override
  Widget build(BuildContext context) => ZTap(
    label: _empty
        ? 'How was it?'
        : [_title, if (note.isNotEmpty) note].join(', '),
    corner: ZSize.cardCorner,
    onTap: onTap,
    child: ZCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 18, 12),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: _empty ? _question(context) : _said(context),
      ),
    ),
  );

  Widget _question(BuildContext context) => const Padding(
    padding: EdgeInsets.only(left: 4),
    child: Row(
      spacing: 12,
      children: [
        Expanded(child: Text('How was it?', style: ZText.name)),
        ZGlyph(ZIcon.add, size: 20),
      ],
    ),
  );

  Widget _said(BuildContext context) => Row(
    spacing: 12,
    children: [
      Container(
        width: 48,
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: context.z.page,
          borderRadius: const BorderRadius.all(
            Radius.circular(ZSize.iconCorner),
          ),
        ),
        child: mood == null ? null : MoodFace(mood!, size: 34),
      ),
      Expanded(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_title, style: ZText.name),
            if (note.isNotEmpty)
              Text(
                note,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: ZText.small.copyWith(color: context.z.inkSoft),
              ),
          ],
        ),
      ),
      ZGlyph(ZIcon.edit, size: 20, color: context.z.inkSoft),
    ],
  );
}
