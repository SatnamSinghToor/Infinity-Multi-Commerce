// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for edit mode provider.

import 'package:flutter/foundation.dart';

class EditModeProvider extends ChangeNotifier {
  bool _enabled = false;

  bool get enabled => _enabled;

  void set(bool value) {
    if (_enabled == value) return;
    _enabled = value;
    notifyListeners();
  }

  void toggle() => set(!_enabled);
}
