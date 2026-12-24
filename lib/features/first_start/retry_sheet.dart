import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../domain/plan.dart';
import '../../domain/stores.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/surfaces.dart';
import 'first_start_save.dart';

/// What could not be saved after the profile, to try again. It opens above the
/// page that follows the first start.
// policy: allow-public-api the sheet of the first start page.
void showRetrySheet(
  BuildContext page,
  AppStores stores, {
  required List<FirstStartPart> failed,
  required double? bodyWeight,
  required StarterPlan? plan,
}) {
  final left = ValueNotifier(failed);
  var busy = false;

  Future<void> retry(BuildContext sheet) async {
    if (busy) return;
    busy = true;
    final still = await saveFirstStart(
      stores,
      profile: null,
      bodyWeight: left.value.contains(FirstStartPart.bodyWeight)
          ? bodyWeight
          : null,
      plan: left.value.contains(FirstStartPart.plan) ? plan : null,
    );
    busy = false;
    if (!sheet.mounted) return;
    if (still.isEmpty) return Navigator.of(sheet).pop();
    left.value = still;
    showZNote(sheet, still.first.problem);
  }

  unawaited(
    showZSheet<void>(
      page,
      title: 'Not everything was saved',
      builder: (sheet) => ValueListenableBuilder(
        valueListenable: left,
        builder: (context, parts, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final part in parts)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Text(part.problem, style: ZText.body),
              ),
          ],
        ),
      ),
      bottom: (sheet) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 4,
        children: [
          ZButton('Try again', onPressed: () => unawaited(retry(sheet))),
          ZButton(
            'Not now',
            kind: ZButtonKind.quiet,
            onPressed: () => Navigator.of(sheet).pop(),
          ),
        ],
      ),
    ),
  );
}
