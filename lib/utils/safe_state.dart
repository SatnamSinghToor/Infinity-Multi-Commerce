// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for safe state.

import 'package:flutter/widgets.dart';

extension SafeSetState<T extends StatefulWidget> on State<T> {
  void safeSetState(VoidCallback fn) {
    // ignore: invalid_use_of_protected_member
    if (mounted) setState(fn);
  }
}
