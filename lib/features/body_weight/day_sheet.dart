import 'dart:async';

import 'package:logging/logging.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/stores.dart';
import '../../domain/weight_points.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/surfaces.dart';
import 'entry_card.dart';
import 'weight_data.dart';

final _logger = Logger('BodyWeightDay');

/// Changes or deletes the weight of a past [day], with a way back.
void showWeightDay(
  BuildContext page, {
  required WeightData data,
  required WeightPoint day,
  required ProfileStore store,
}) {
  final turned = ValueNotifier<double?>(null);
  Future<void> change(BuildContext sheet, double? kg, String done) async {
    try {
      final undo = await store.changeBodyWeight(day.from, kg);
      if (page.mounted) {
        showZNote(page, done, onUndo: () => unawaited(_takeBack(page, undo)));
      }
      if (sheet.mounted) Navigator.of(sheet).pop();
    } catch (error, stackTrace) {
      _logger.severe("Couldn't change a body weight", error, stackTrace);
      if (sheet.mounted) showZNote(sheet, "Couldn't save the body weight");
    }
  }

  unawaited(
    showZSheet<void>(
      page,
      title: longDayText(day.from, data.today),
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ValueListenableBuilder(
            valueListenable: turned,
            builder: (context, kg, _) => Text(
              kg == null || data.shown(kg) == data.shown(day.kg)
                  ? ''
                  : 'Before: ${data.amount(data.shown(day.kg))}',
              style: ZText.small.copyWith(color: context.z.inkSoft),
            ),
          ),
          const SizedBox(height: 14),
          WeightRuler(
            data: data,
            turned: turned,
            startKg: day.kg,
            label: 'Weight of ${longDayText(day.from, data.today)}',
            onWhite: true,
          ),
          const SizedBox(height: 4),
        ],
      ),
      bottom: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 4,
        children: [
          ZButton(
            'Save for ${weekdayName(day.from)}',
            onPressed: () => unawaited(
              turned.value == null
                  ? Navigator.of(context).maybePop()
                  : change(context, turned.value, 'Weight changed'),
            ),
          ),
          ZButton(
            'Delete',
            kind: ZButtonKind.quiet,
            danger: true,
            onPressed: () => unawaited(change(context, null, 'Weight deleted')),
          ),
        ],
      ),
    ).whenComplete(turned.dispose),
  );
}

Future<void> _takeBack(BuildContext page, Undo undo) async {
  try {
    await undo();
  } catch (error, stackTrace) {
    _logger.severe("Couldn't undo the body weight", error, stackTrace);
    if (page.mounted) showZNote(page, "Couldn't undo");
  }
}
