import 'dart:async';

import 'package:flutter/foundation.dart';

/// Tells the PDF viewer when the pages have stopped moving.
///
/// A sharp layer is only worth rendering once a page is at rest, so scroll
/// and zoom report every movement through [moved]. The signal leaves rest
/// on the first movement and comes back to rest [quiet] after the last one.
/// It starts not at rest, so a freshly opened document gets its first rest.
final class PdfRestSignal extends ChangeNotifier {
  new() {
    _startQuietTimer();
  }

  /// How long the pages must stay still before they count as at rest.
  static const Duration quiet = Duration(milliseconds: 200);

  Timer? _timer;
  bool _atRest = false;

  bool get atRest => _atRest;

  /// Reports a scroll or zoom. Notifies only when this ends a rest.
  void moved() {
    if (_atRest) {
      _atRest = false;
      notifyListeners();
    }
    _startQuietTimer();
  }

  void _startQuietTimer() {
    _timer?.cancel();
    _timer = Timer(quiet, _settle);
  }

  void _settle() {
    _atRest = true;
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
