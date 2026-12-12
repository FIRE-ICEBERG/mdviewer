import 'package:flutter/widgets.dart';

/// Opens the search of the visible document.
class FindIntent extends Intent {
  const new();
}

/// Closes the visible document, or its search when that is open.
class CloseDocumentIntent extends Intent {
  const new();
}

/// How a zoom command changes the size.
enum SizeStep { larger, smaller, actual }

/// Changes the size of the visible document.
class ResizeIntent extends Intent {
  const new(this.step);

  final SizeStep step;
}

/// Sends [intent] to the widget that has the primary focus.
///
/// Returns true when an enabled action handled it; false when nothing did,
/// including when there is no focus. Never throws for a missing focus.
bool sendToFocus(Intent intent) {
  final context = FocusManager.instance.primaryFocus?.context;
  if (context == null || !context.mounted) return false;
  final action = Actions.maybeFind<Intent>(context, intent: intent);
  if (action == null) return false;
  final (enabled, _) = Actions.of(context)
      .invokeActionIfEnabled(action, intent, context);
  return enabled;
}
