import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'browser_history.dart';

/// A dialog with an address of its own, so that it is a step in the browser
/// history like a page: the browser's back button closes it (and only it),
/// and its address, entered anew (by a refresh, the browser's forward button
/// or a link), opens it again.
///
/// Its route is a child of the route of the page it opens over (see
/// [routedDialogRoute]), so the page stays as it was under it. What it shows
/// comes from its address alone, so it does its work itself (e.g. keeps the
/// changes) and closes with [Navigator.pop]; nobody waits for its result.
class RoutedDialog{

  final WidgetBuilder builder;
  final bool barrierDismissible;

  const RoutedDialog(this.builder, {this.barrierDismissible = true});

}

/// Opens the dialog at [location] (of a [routedDialogRoute]) from within the
/// app: a new step in the history, which closing it from inside takes back.
void openRoutedDialog(BuildContext context, String location) =>
    GoRouter.of(context).go(location, extra: _openedHere);

/// Marks the dialogs opened by [openRoutedDialog]. A plain string, so that
/// the router keeps it in the history entry, and the forward button brings it
/// back.
const String _openedHere = 'routedDialog:openedHere';

/// The route of the dialogs at [path], under the route of the page they open
/// over, shown by [parentNavigatorKey] (the root navigator, to cover the
/// whole app as [showDialog] does). [dialogAt] tells what the address shows;
/// null — nothing (e.g. a part that is no more), which leads to the page.
GoRoute routedDialogRoute({
  required String path,
  required GlobalKey<NavigatorState> parentNavigatorKey,
  required RoutedDialog? Function(BuildContext context, GoRouterState state) dialogAt,
}) => GoRoute(
  path: path,
  parentNavigatorKey: parentNavigatorKey,
  redirect: (context, state) => dialogAt(context, state) == null ? _parentLocation(state.uri, path) : null,
  pageBuilder: (context, state) => _RoutedDialogPage(
    dialogAt(context, state)!,
    openedHere: state.extra == _openedHere,
    parentLocation: _parentLocation(state.uri, path),
    key: state.pageKey,
  ),
);

/// The location of the page under the dialog at [uri] of the route [path]:
/// `/song/k/edycja/2` → `/song/k` for `edycja/:part`.
String _parentLocation(Uri uri, String path) {
  int own = _segments(path).length;
  List<String> segments = _segments(uri.path);
  return '/${segments.take(segments.length - own).join('/')}';
}

List<String> _segments(String path) => path.split('/').where((s) => s.isNotEmpty).toList();

class _RoutedDialogPage extends Page<void>{

  final RoutedDialog dialog;

  /// Whether it was opened by [openRoutedDialog], so that the history entry
  /// before its own is the page under it.
  final bool openedHere;

  final String parentLocation;

  const _RoutedDialogPage(this.dialog, {required this.openedHere, required this.parentLocation, super.key});

  @override
  Route<void> createRoute(BuildContext context) => _RoutedDialogRoute(context, this);

}

/// A [DialogRoute] which, closed from inside while there is a browser
/// history, leaves the closing to the router: it steps back in the history,
/// when the step before is the page under it, or else puts the page in place
/// of its own step — either way the router then takes the dialog away, as it
/// does when the back button is pressed.
class _RoutedDialogRoute extends DialogRoute<void>{

  final _RoutedDialogPage page;

  /// Whether it has been closed from inside and is on its way out.
  bool _closing = false;

  _RoutedDialogRoute(BuildContext context, this.page):
        super(
        context: context,
        settings: page,
        builder: page.dialog.builder,
        barrierDismissible: page.dialog.barrierDismissible,
        barrierColor: Theme.of(context).dialogTheme.barrierColor ?? Colors.black54,
        barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      );

  /// Whether the router is taking the dialog away (its page is gone, after
  /// a step back in the history), rather than the dialog being closed from
  /// inside.
  bool get _takenAwayByRouter => !(navigator?.widget.pages.contains(settings) ?? false);

  /// With a browser history, closing from inside turns into a change of the
  /// address (see [didPop]), which leaves the route where it is for now: the
  /// router must not take it away on its own, until it does so itself.
  @override
  bool get willHandlePopInternally =>
      (browserHistoryBack != null && !_takenAwayByRouter) || super.willHandlePopInternally;

  @override
  bool didPop(void result) {
    if(_takenAwayByRouter) return super.didPop(result);

    // Closed twice (a double click): the first one counts. Stepping back
    // twice would leave the page too.
    if(_closing) return false;
    _closing = true;

    void Function()? historyBack = browserHistoryBack;
    if(historyBack == null) return super.didPop(result);

    // Stays until the router takes it away.
    if(page.openedHere)
      historyBack();
    else {
      // Entered anew (a link, a refresh): the step before may be another
      // page, or another site.
      BuildContext context = navigator!.context;
      GoRouter router = GoRouter.of(context);
      Router.neglect(context, () => router.go(page.parentLocation));
    }
    return false;
  }

}
