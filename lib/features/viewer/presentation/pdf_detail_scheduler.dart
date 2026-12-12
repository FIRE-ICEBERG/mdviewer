import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mdviewer/features/viewer/presentation/pdf_providers.dart';

/// A rendered region of a page and the request it answers.
typedef PdfDetailLayer = ({PdfDetailRequest request, Uint8List bytes});

/// Starts the sharp-region renders of one PDF, one at a time.
///
/// The native side renders on a single serial queue, so every request that
/// reaches it delays all the others, and a render cannot be cancelled once it
/// has begun. Pages therefore say what they want (`want`) and a request that
/// becomes obsolete before its turn never starts. When the render in flight
/// finishes, the page that asked last goes next.
///
/// Finished layers are kept here, one per page, so the provider that rendered
/// them can release its own copy at once. Listeners hear about every new layer.
final class PdfDetailScheduler extends ChangeNotifier {
  new(this._listen);

  /// Starts watching `request`; returns the function that stops it.
  final VoidCallback Function(
    PdfDetailRequest request,
    void Function(AsyncValue<Uint8List> next) onChange,
  )
  _listen;

  /// Wanted but not started, oldest first. The last one starts next.
  final _pending = <int, PdfDetailRequest>{};

  /// What each page wants now, whether started or not.
  final _latest = <int, PdfDetailRequest>{};

  final _layers = <int, PdfDetailLayer>{};

  PdfDetailRequest? _inFlight;
  VoidCallback? _stopWatching;
  bool _disposed = false;

  /// The newest finished layer of [page], or null.
  PdfDetailLayer? layer(int page) => _layers[page];

  /// Says what [page] wants: [request], or nothing for null, which also drops
  /// its layer. Starts a render when none is in flight.
  void want(int page, PdfDetailRequest? request) {
    if (_disposed) return;
    if (request == null) {
      _pending.remove(page);
      _latest.remove(page);
      _layers.remove(page);
      return;
    }
    _latest[page] = request;
    if (_layers[page]?.request == request || _inFlight == request) {
      _pending.remove(page);
      return;
    }
    if (_pending[page] == request) return;
    _pending
      ..remove(page)
      ..[page] = request;
    _pump();
  }

  void _pump() {
    if (_inFlight != null || _pending.isEmpty) return;
    final request = _pending.values.last;
    _pending.remove(request.page);
    _inFlight = request;
    _stopWatching = _listen(request, (next) {
      if (next is AsyncLoading) return;
      // Not inside the provider's own notification.
      scheduleMicrotask(() => _finish(request, next));
    });
  }

  void _finish(PdfDetailRequest request, AsyncValue<Uint8List> result) {
    if (_disposed || _inFlight != request) return;
    _stopWatching?.call();
    _stopWatching = null;
    _inFlight = null;
    // Only what the page wants now is kept. A render the page has since
    // replaced, or stopped wanting, is dropped: the page is content with its
    // current layer or has its newest wish waiting. A failed render leaves
    // the page as it was; the next rest asks again.
    if (_latest[request.page] == request) {
      if (result case AsyncData(:final value)) {
        _layers[request.page] = (request: request, bytes: value);
        notifyListeners();
      }
    }
    _pump();
  }

  @override
  void dispose() {
    _disposed = true;
    _stopWatching?.call();
    _stopWatching = null;
    super.dispose();
  }
}
