import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/routes.dart';
import '../../domain/insights.dart';
import '../../domain/muscle.dart';
import '../../domain/profile.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/figure.dart';
import '../../ui/surfaces.dart';
import 'profile_controller.dart';

/// Name, figure and the way to the body weight. Changes apply at once, and
/// after the sheet is closed they can be undone.
void showEditProfileSheet(BuildContext context, ProfileController controller) {
  final before = controller.profile;
  var cleared = false;
  unawaited(
    showZSheet<void>(
      context,
      title: 'Edit profile',
      builder: (sheet) => _Content(
        controller,
        onCleared: (value) => cleared = value,
        onBodyWeight: () {
          Navigator.of(sheet).pop();
          unawaited(Routes.bodyWeight(context));
        },
      ),
      bottom: (sheet) =>
          ZButton('Done', onPressed: () => Navigator.of(sheet).pop()),
    ).whenComplete(() {
      // A profile needs a name, so an emptied field keeps the old one.
      if (cleared) controller.apply((p) => p.copyWith(name: before.name));
      if (context.mounted) _sayChanged(context, controller, before);
    }),
  );
}

void _sayChanged(
  BuildContext context,
  ProfileController controller,
  Profile before,
) {
  final now = controller.profile;
  if (now.name == before.name && now.figure == before.figure) return;
  showZNote(
    context,
    'Profile changed',
    onUndo: () => controller.apply(
      (p) => p.copyWith(name: before.name, figure: before.figure),
    ),
  );
}

class _Content extends StatefulWidget {
  const _Content(
    this.controller, {
    required this.onCleared,
    required this.onBodyWeight,
  });
  final ProfileController controller;
  final ValueChanged<bool> onCleared;
  final VoidCallback onBodyWeight;

  @override
  State<_Content> createState() => _ContentState();
}

class _ContentState extends State<_Content> {
  late final _name = TextEditingController(
    text: widget.controller.profile.name,
  );
  late var _failures = widget.controller.failures;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_takeBack);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_takeBack);
    _name.dispose();
    super.dispose();
  }

  /// After a failed write the field shows the stored name again.
  void _takeBack() {
    if (widget.controller.failures == _failures) return;
    _failures = widget.controller.failures;
    _name.text = widget.controller.profile.name;
    widget.onCleared(false);
  }

  void _rename(String text) {
    final name = text.trim();
    widget.onCleared(name.isEmpty);
    if (name.isEmpty || name == widget.controller.profile.name) return;
    widget.controller.apply((p) => p.copyWith(name: name));
  }

  @override
  Widget build(BuildContext context) {
    final soft = ZText.small.copyWith(color: context.z.inkSoft);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(child: Text('Name', style: soft)),
        const SizedBox(height: 6),
        ZTextField(label: 'Name', controller: _name, onChanged: _rename),
        const SizedBox(height: 16),
        ListenableBuilder(
          listenable: widget.controller,
          builder: (context, _) => _figure(context, soft),
        ),
        const SizedBox(height: 12),
        _bodyWeight(context),
        const SizedBox(height: 6),
      ],
    );
  }

  Widget _figure(BuildContext context, TextStyle soft) {
    final shape = widget.controller.profile.figure;
    return Row(
      spacing: 18,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              Text('Figure', style: soft),
              ZSegments<FigureShape>(
                choices: const [
                  ZChoice(FigureShape.female, 'Female'),
                  ZChoice(FigureShape.male, 'Male'),
                ],
                selected: shape,
                onChanged: (figure) =>
                    widget.controller.apply((p) => p.copyWith(figure: figure)),
              ),
            ],
          ),
        ),
        SizedBox(
          width: 54,
          height: 112,
          child: BodyFigure(
            shape: shape,
            side: FigureSide.front,
            tones: const {},
            semanticLabel: 'Body figure used in the app',
          ),
        ),
      ],
    );
  }

  Widget _bodyWeight(BuildContext context) {
    final insights = AppScope.of(context).insights;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: context.z.line)),
      ),
      child: Padding(
        padding: const EdgeInsets.only(top: 1),
        child: ListenableBuilder(
          listenable: Listenable.merge([widget.controller, insights]),
          builder: (context, _) {
            final kg = insights.bodyWeight(Timeframe.months6).latestKg;
            return ZRow(
              title: 'Body weight',
              value: kg == null
                  ? null
                  : bodyWeightText(kg, widget.controller.profile.unit),
              kind: ZRowKind.setting,
              arrow: true,
              divider: false,
              onTap: widget.onBodyWeight,
            );
          },
        ),
      ),
    );
  }
}
