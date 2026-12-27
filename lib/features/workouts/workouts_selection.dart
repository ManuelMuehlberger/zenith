import 'package:material_ui/material_ui.dart';

/// Which card and which folder are open. One of each at most.
class WorkoutsSelection extends ChangeNotifier {
  /// Null until the user chooses, empty when every card is closed.
  String? _plan;
  String? _folder;

  /// The workout the page starts with, the first one outside folders.
  String? first;

  String? get openFolder => _folder;

  String? get openPlan => switch (_plan) {
    null => first,
    '' => null,
    final plan => plan,
  };

  /// Opens a card, or closes it when it is the open one.
  void togglePlan(String id) {
    _plan = openPlan == id ? '' : id;
    notifyListeners();
  }

  /// Opens a folder, or closes the open one. No card stays open.
  void toggleFolder(String id) => _showFolder(_folder == id ? null : id);

  void showFolder(String id) => _showFolder(id);

  /// The card that is open stays the open one, also when another one becomes
  /// the first. With [closing] that one is closed.
  void settle({String? closing}) {
    final open = openPlan ?? '';
    _plan = open == closing ? '' : open;
    notifyListeners();
  }

  /// Opens the folder [id], or none, and leaves the cards as they are.
  void swapFolder(String? id) {
    if (id == _folder) return;
    _folder = id;
    notifyListeners();
  }

  void _showFolder(String? id) {
    _folder = id;
    _plan = '';
    notifyListeners();
  }
}

/// Builds again only when [select] gives something else, so that opening a
/// card leaves the others as they are.
class SelectionBuilder<T> extends StatefulWidget {
  const SelectionBuilder({
    required this.selection,
    required this.select,
    required this.builder,
    super.key,
  });
  final Listenable selection;
  final T Function() select;
  final Widget Function(BuildContext context, T value) builder;

  @override
  State<SelectionBuilder<T>> createState() => _SelectionBuilderState<T>();
}

class _SelectionBuilderState<T> extends State<SelectionBuilder<T>> {
  late T _value;

  void _changed() {
    final next = widget.select();
    if (next != _value) setState(() => _value = next);
  }

  @override
  void initState() {
    super.initState();
    widget.selection.addListener(_changed);
  }

  @override
  void didUpdateWidget(SelectionBuilder<T> old) {
    super.didUpdateWidget(old);
    if (old.selection == widget.selection) return;
    old.selection.removeListener(_changed);
    widget.selection.addListener(_changed);
  }

  @override
  void dispose() {
    widget.selection.removeListener(_changed);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _value = widget.select();
    return widget.builder(context, _value);
  }
}
