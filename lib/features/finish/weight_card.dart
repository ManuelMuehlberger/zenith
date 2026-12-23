import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/amounts.dart';
import '../../ui/icons.dart';
import '../../ui/press.dart';
import '../../ui/surfaces.dart';
import 'finish_data.dart';
import 'finish_draft.dart';

const _height = 72.0;

/// The body weight of today: added or changed, saved with the workout.
class WeightCard extends StatelessWidget {
  const WeightCard({required this.data, required this.draft, super.key});
  final FinishData data;
  final FinishDraft draft;

  Future<void> _change(BuildContext context) async {
    final kg = await showBodyWeightSheet(
      context,
      kg: draft.bodyWeightKg.value ?? data.todayKg ?? data.startKg,
      unit: data.unit,
    );
    if (kg != null) draft.bodyWeightKg.value = kg;
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: draft.bodyWeightKg,
    builder: (context, typed, _) {
      final kg = typed ?? data.todayKg;
      final text = kg == null ? null : bodyWeightText(kg, data.unit);
      return ZTap(
        label: text == null ? 'Body weight, add' : 'Body weight, $text, change',
        corner: ZSize.cardCorner,
        onTap: () => unawaited(_change(context)),
        child: ZCard(
          surface: ZSurface.steel,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: _height),
            child: _content(text),
          ),
        ),
      );
    },
  );

  Widget _content(String? text) => Row(
    spacing: 8,
    children: [
      const Expanded(child: Text('Body weight', style: ZText.label)),
      Text(text ?? 'Add', style: text == null ? ZText.name : ZText.heading),
      ZGlyph(
        text == null ? ZIcon.add : ZIcon.edit,
        size: text == null ? 20 : 16,
      ),
    ],
  );
}
