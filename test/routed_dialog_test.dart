import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:harcapp_web/common/routed_dialog/browser_history.dart';
import 'package:harcapp_web/common/routed_dialog/routed_dialog.dart';

import 'support/fake_browser.dart';

/// A page that counts taps, to tell whether it stayed as it was.
class _CounterPage extends StatefulWidget {
  const _CounterPage();

  static int created = 0;

  @override
  State<_CounterPage> createState() => _CounterPageState();
}

class _CounterPageState extends State<_CounterPage> {
  int count = 0;

  @override
  void initState() {
    super.initState();
    _CounterPage.created++;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Column(children: [
      Text('count $count'),
      TextButton(onPressed: () => setState(() => count++), child: const Text('tap')),
    ]),
  );
}

/// What the dialogs did: which were closed with their button.
final List<String> _confirmed = [];

/// Dialogs `1` and `2` exist; `2` is not dismissible by a tap outside.
RoutedDialog? _dialogAt(BuildContext context, GoRouterState state) {
  final String id = state.pathParameters['id']!;
  if (id != '1' && id != '2') return null;
  return RoutedDialog(
    (context) => Center(child: Card(child: TextButton(
      onPressed: () {
        _confirmed.add(id);
        Navigator.pop(context);
      },
      child: Text('ok $id'),
    ))),
    barrierDismissible: id != '2',
  );
}

GoRouter _router() {
  final rootKey = GlobalKey<NavigatorState>();
  return GoRouter(
    navigatorKey: rootKey,
    initialLocation: '/',
    routes: [
      ShellRoute(
        navigatorKey: GlobalKey<NavigatorState>(),
        builder: (context, state, child) => child,
        routes: [
          GoRoute(path: '/', builder: (context, state) => const Scaffold(body: Text('home'))),
          GoRoute(
            path: '/song',
            pageBuilder: (context, state) => const NoTransitionPage(child: _CounterPage()),
            routes: [routedDialogRoute(path: 'edycja/:id', parentNavigatorKey: rootKey, dialogAt: _dialogAt)],
          ),
        ],
      ),
    ],
  );
}

Future<(FakeBrowser, GoRouter)> _pumpApp(WidgetTester tester) async {
  _CounterPage.created = 0;
  _confirmed.clear();
  final browser = FakeBrowser(tester);
  // On the web, as the app runs; the test off the web turns it off.
  debugBrowserHistoryBack = browser.back;
  final router = _router();
  addTearDown(router.dispose);
  await tester.pumpWidget(MaterialApp.router(routerConfig: router));
  await tester.pumpAndSettle();
  router.go('/song');
  await tester.pumpAndSettle();
  await tester.tap(find.text('tap'));
  await tester.pump();
  return (browser, router);
}

/// Opens dialog [id] over the counter page, from within the app.
Future<void> _openDialog(WidgetTester tester, [String id = '1']) async {
  openRoutedDialog(tester.element(find.byType(_CounterPage)), '/song/edycja/$id');
  await tester.pumpAndSettle();
}

void _expectPageAsItWas() {
  expect(find.textContaining('ok '), findsNothing);
  expect(find.text('count 1'), findsOneWidget);
  expect(_CounterPage.created, 1);
}

void main() {
  tearDown(() => debugBrowserHistoryBack = null);

  testWidgets('opens as a step of its own in the history, over the page as it was', (tester) async {
    final (browser, _) = await _pumpApp(tester);
    await _openDialog(tester);

    expect(find.text('ok 1'), findsOneWidget);
    expect(find.text('count 1', skipOffstage: false), findsOneWidget);
    expect(_CounterPage.created, 1);
    expect(browser.trail, ['/', '/song', '/song/edycja/1']);
  });

  testWidgets('the browser back button closes it, and only it', (tester) async {
    final (browser, _) = await _pumpApp(tester);
    int backs = 0;
    debugBrowserHistoryBack = () {
      backs++;
      browser.back();
    };
    await _openDialog(tester);

    browser.back();
    await tester.pumpAndSettle();

    _expectPageAsItWas();
    // The app did not step back on its own as well.
    expect(backs, 0);
    expect(browser.trail, ['/', '/song']);
    expect(_confirmed, isEmpty);
  });

  testWidgets('closed from inside: steps back in the history', (tester) async {
    final (browser, _) = await _pumpApp(tester);
    int backs = 0;
    debugBrowserHistoryBack = () {
      backs++;
      browser.back();
    };
    await _openDialog(tester);

    await tester.tap(find.text('ok 1'));
    await tester.pumpAndSettle();

    _expectPageAsItWas();
    expect(backs, 1);
    // The dialog's step was taken back, not covered by a new one.
    expect(browser.trail, ['/', '/song']);
    expect(_confirmed, ['1']);
  });

  testWidgets('closed twice at once: steps back once', (tester) async {
    final (browser, _) = await _pumpApp(tester);
    int backs = 0;
    // As in a browser: the step back comes a moment later.
    debugBrowserHistoryBack = () {
      backs++;
      Future.microtask(browser.back);
    };
    await _openDialog(tester);

    final navigator = Navigator.of(tester.element(find.text('ok 1')));
    navigator.pop();
    navigator.pop();
    await tester.pumpAndSettle();

    _expectPageAsItWas();
    expect(backs, 1);
    expect(browser.location, '/song');
  });

  testWidgets('a tap outside dismisses it, as the back button does', (tester) async {
    final (browser, _) = await _pumpApp(tester);
    await _openDialog(tester);

    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();

    _expectPageAsItWas();
    expect(browser.trail, ['/', '/song']);
    expect(_confirmed, isEmpty);
  });

  testWidgets('not dismissible: a tap outside leaves it open', (tester) async {
    final (browser, _) = await _pumpApp(tester);
    await _openDialog(tester, '2');

    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();

    expect(find.text('ok 2'), findsOneWidget);
    expect(browser.location, '/song/edycja/2');
  });

  testWidgets('back, then forward: open again, and closing it steps back again', (tester) async {
    final (browser, _) = await _pumpApp(tester);
    final backs = <int>[0];
    debugBrowserHistoryBack = () {
      backs[0]++;
      browser.back();
    };
    await _openDialog(tester);

    browser.back();
    await tester.pumpAndSettle();
    browser.forward();
    await tester.pumpAndSettle();

    expect(find.text('ok 1'), findsOneWidget);
    expect(find.text('count 1', skipOffstage: false), findsOneWidget);
    expect(_CounterPage.created, 1);

    await tester.tap(find.text('ok 1'));
    await tester.pumpAndSettle();

    _expectPageAsItWas();
    expect(backs[0], 1);
    expect(browser.trail, ['/', '/song']);
  });

  testWidgets('its address entered anew opens it over the page', (tester) async {
    final (browser, _) = await _pumpApp(tester);

    await browser.open('/song/edycja/1');
    await tester.pumpAndSettle();

    expect(find.text('ok 1'), findsOneWidget);
    expect(find.text('count 1', skipOffstage: false), findsOneWidget);
    expect(browser.location, '/song/edycja/1');
  });

  testWidgets('entered anew, closed from inside: the page takes its step, no step back', (tester) async {
    final (browser, _) = await _pumpApp(tester);
    int backs = 0;
    debugBrowserHistoryBack = () {
      backs++;
      browser.back();
    };
    // As from a link: the step before is not the page under it.
    await browser.open('/');
    await tester.pumpAndSettle();
    await browser.open('/song/edycja/1');
    await tester.pumpAndSettle();

    await tester.tap(find.text('ok 1'));
    await tester.pumpAndSettle();

    expect(find.textContaining('ok '), findsNothing);
    expect(backs, 0);
    expect(browser.trail, ['/', '/song', '/', '/song']);
    expect(_confirmed, ['1']);
  });

  testWidgets('an address of no dialog leads to the page', (tester) async {
    final (browser, _) = await _pumpApp(tester);

    await browser.open('/song/edycja/3');
    await tester.pumpAndSettle();

    _expectPageAsItWas();
    expect(browser.location, '/song');
  });

  testWidgets('off the web: closes as a plain dialog', (tester) async {
    final (browser, _) = await _pumpApp(tester);
    debugBrowserHistoryBack = null;
    await _openDialog(tester);

    await tester.tap(find.text('ok 1'));
    await tester.pumpAndSettle();

    _expectPageAsItWas();
    expect(browser.location, '/song');
    expect(_confirmed, ['1']);
  });
}
