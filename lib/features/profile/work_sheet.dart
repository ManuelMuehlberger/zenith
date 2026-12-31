import 'package:material_ui/material_ui.dart';

import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/surfaces.dart';

/// A button of [showWorkSheet].
// policy: allow-public-api the choices are made where the sheet is opened.
class WorkChoice<T> {
  /// Its answer closes the sheet. With null it stays open. Without [work] the
  /// button cannot be used yet, and its [label] says what is missing.
  const WorkChoice(
    this.label,
    this.work, {
    this.kind = ZButtonKind.main,
    this.danger = false,
  }) : answer = null,
       _closes = false;

  /// Closes the sheet at once with [answer].
  const WorkChoice.close(
    this.label, {
    this.answer,
    this.kind = ZButtonKind.quiet,
    this.danger = false,
  }) : work = null,
       _closes = true;

  final String label;
  final Future<T?> Function()? work;
  final T? answer;
  final ZButtonKind kind;
  final bool danger;
  final bool _closes;
}

/// A sheet whose buttons do something that can take a while. Until it is done
/// none of them can be used. A person who closes the sheet meanwhile does not
/// stop it: the answer comes all the same. With [starts] the first one begins by
/// itself. The [choices] are asked for again when [changes] says so.
Future<T?> showWorkSheet<T>(
  BuildContext context, {
  required String title,
  required WidgetBuilder builder,
  required List<WorkChoice<T>> Function() choices,
  Listenable? changes,
  String? above,
  bool starts = false,
}) async {
  Future<T?>? running;
  final answer = await showZSheet<T>(
    context,
    title: title,
    above: above,
    builder: (sheet) => Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: builder(sheet),
    ),
    bottom: (_) => ListenableBuilder(
      listenable: changes ?? Listenable.merge(const []),
      builder: (_, _) => _Choices<T>(
        choices(),
        starts: starts,
        onRunning: (work) => running = work,
      ),
    ),
  );
  return answer ?? await running;
}

class _Choices<T> extends StatefulWidget {
  const _Choices(this.choices, {required this.starts, required this.onRunning});
  final List<WorkChoice<T>> choices;
  final bool starts;
  final ValueChanged<Future<T?>> onRunning;

  @override
  State<_Choices<T>> createState() => _ChoicesState<T>();
}

class _ChoicesState<T> extends State<_Choices<T>> {
  /// The label of the button that is at it.
  String? _busy;

  @override
  void initState() {
    super.initState();
    if (widget.starts) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _tap(widget.choices.first).ignore();
      });
    }
  }

  Future<void> _tap(WorkChoice<T> choice) async {
    if (_busy != null) return;
    if (choice._closes) return Navigator.of(context).pop(choice.answer);
    final work = choice.work!();
    widget.onRunning(work);
    setState(() => _busy = choice.label);
    T? answer;
    try {
      answer = await work;
    } finally {
      if (mounted) {
        if (answer != null) {
          Navigator.of(context).pop(answer);
        } else {
          setState(() => _busy = null);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 4,
    children: [
      for (final choice in widget.choices)
        ZButton(
          choice.label == _busy ? 'One moment' : choice.label,
          kind: choice.kind,
          danger: choice.danger,
          onPressed: _busy != null || choice.work == null && !choice._closes
              ? null
              : () => _tap(choice),
        ),
    ],
  );
}

/// Why a step was not done, read out at once.
// policy: allow-public-api on the sheets that ask for something.
class WorkProblem extends StatelessWidget {
  const WorkProblem(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Text(text, style: ZText.small.copyWith(color: context.z.danger)),
  );
}
