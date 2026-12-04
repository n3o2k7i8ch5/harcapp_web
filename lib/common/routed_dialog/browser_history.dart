import 'package:flutter/foundation.dart';

import 'browser_history_stub.dart'
    if (dart.library.js_interop) 'browser_history_web.dart' as platform;

/// Steps the browser one entry back in its history, as its back button does;
/// null where there is no browser history (off the web).
void Function()? get browserHistoryBack => debugBrowserHistoryBack ?? platform.browserHistoryBack;

/// Stands in for [browserHistoryBack] in tests.
@visibleForTesting
void Function()? debugBrowserHistoryBack;
