import 'package:flutter/foundation.dart';

/// Whether the exercises of the active workout can be dragged to reorder them.
class ReorderService extends ChangeNotifier {
  static final ReorderService _instance = ReorderService._internal();
  factory ReorderService() => _instance;
  ReorderService._internal();

  static ReorderService get instance => _instance;

  bool _isReorderMode = false;
  bool get isReorderMode => _isReorderMode;

  void toggleReorderMode() {
    _isReorderMode = !_isReorderMode;
    notifyListeners();
  }
}
