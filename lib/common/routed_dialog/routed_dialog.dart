import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'browser_history.dart';

/// A dialog with an address of its own, so that it is a step in the browser
/// history like a page: the browser's back button closes it (and only it),
/// and closing it from inside takes that step back, so that it does not stay
/// in the history either.
///
/// Its route is a child of the route of the page it opens over (see
/// [routedDialogRoute]), so the page stays as it was under it. The dialog
/// lives only as long as it is open: its address entered anew (by a refresh,
/// the browser's forward button or a link) leads to the page instead.
///
/// Completes with what the dialog was closed with ([Navigator.pop]), null
/// when it was dismissed or closed by the browser.
Future<T?> showRoutedDialog<T>(
  BuildContext context, {
  required String location,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) {
  NavigatorState navigator = Navigator.of(context, rootNavigator: true);
  _RoutedDialogRequest<T> request = _RoutedDialogRequest<T>(
    builder: builder,
    barrierDismissible: barrierDismissible,
    // As [showDialog] does: the dialog sees the themes of where it is opened.
    themes: InheritedTheme.capture(from: context, to: navigator.context),
  );
  GoRouter.of(context).go(location, extra: request);
  return request.result;
}

/// The route of dialogs shown with [showRoutedDialog] at [path], under the
/// route of the page they open over, shown by [parentNavigatorKey] (the root
/// navigator, to cover the whole app as [showDialog] does).
GoRoute routedDialogRoute({
  required String path,
  required GlobalKey<NavigatorState> parentNavigatorKey,
}) => GoRoute(
  path: path,
  parentNavigatorKey: parentNavigatorKey,
  // Without the dialog to show: the page it would open over.
  redirect: (context, state) => state.extra is _RoutedDialogRequest ? null : _parentLocation(state.uri),
  pageBuilder: (context, state) => (state.extra as _RoutedDialogRequest).page(state.pageKey),
);

/// The location one level up: `/song/edycja` → `/song`.
String _parentLocation(Uri uri) {
  List<String> segments = uri.pathSegments.where((s) => s.isNotEmpty).toList()..removeLast();
  return '/${segments.join('/')}';
}

/// What [showRoutedDialog] passes to its route: what to show and where to
/// tell how it was closed.
class _RoutedDialogRequest<T>{

  final WidgetBuilder builder;
  final bool barrierDismissible;
  final CapturedThemes themes;

  final Completer<T?> _completer = Completer<T?>();
  Future<T?> get result => _completer.future;

  _RoutedDialogRequest({required this.builder, required this.barrierDismissible, required this.themes});

  void complete(T? value){
    if(!_completer.isCompleted) _completer.complete(value);
  }

  Page<T> page(LocalKey key) => _RoutedDialogPage<T>(this, key: key);

}

class _RoutedDialogPage<T> extends Page<T>{

  final _RoutedDialogRequest<T> request;

  const _RoutedDialogPage(this.request, {super.key});

  @override
  Route<T> createRoute(BuildContext context) => _RoutedDialogRoute<T>(context, this);

}

/// A [DialogRoute] which, closed from inside while there is a browser
/// history, leaves the closing to the history: it steps back, and the router
/// takes the dialog away as it does when the back button is pressed.
class _RoutedDialogRoute<T> extends DialogRoute<T>{

  final _RoutedDialogRequest<T> request;

  /// Whether it has been closed from inside and is on its way out.
  bool _closing = false;

  /// What it was closed with from inside.
  T? _closedWith;

  _RoutedDialogRoute(BuildContext context, _RoutedDialogPage<T> page):
        request = page.request,
        super(
        context: context,
        settings: page,
        builder: page.request.builder,
        themes: page.request.themes,
        barrierDismissible: page.request.barrierDismissible,
        barrierColor: Theme.of(context).dialogTheme.barrierColor ?? Colors.black54,
        barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      );

  /// Whether the router is taking the dialog away (its page is gone, after
  /// a step back in the history), rather than the dialog being closed from
  /// inside.
  bool get _takenAwayByRouter => !(navigator?.widget.pages.contains(settings) ?? false);

  /// With a browser history, closing from inside turns into a step back (see
  /// [didPop]), which leaves the route where it is for now: the router must
  /// not take it away on its own, until it does so itself.
  @override
  bool get willHandlePopInternally =>
      (browserHistoryBack != null && !_takenAwayByRouter) || super.willHandlePopInternally;

  @override
  bool didPop(T? result) {
    if(_takenAwayByRouter) return super.didPop(result);

    // Closed twice (a double click): the first one counts. Stepping back
    // twice would leave the page too.
    if(_closing) return false;
    _closing = true;
    _closedWith = result;

    void Function()? historyBack = browserHistoryBack;
    if(historyBack == null) return super.didPop(result);

    // Stays until the router, back in the history, takes it away.
    historyBack();
    return false;
  }

  @override
  void didComplete(T? result) {
    request.complete(_closing ? _closedWith : result);
    super.didComplete(result);
  }

  @override
  void dispose() {
    // However it went away.
    request.complete(_closedWith);
    super.dispose();
  }

}
