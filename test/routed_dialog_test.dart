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

/// What the last dialog completed with, once it has.
class _Outcome {
  bool done = false;
  bool? value;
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
          routes: [routedDialogRoute(path: 'edycja', parentNavigatorKey: rootKey)],
        ),
      ],
    ),
  ],
  );
}

Future<(FakeBrowser, GoRouter)> _pumpApp(WidgetTester tester) async {
  _CounterPage.created = 0;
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

/// Opens the dialog over the counter page: closing it with its button gives
/// true.
Future<_Outcome> _openDialog(WidgetTester tester, {bool barrierDismissible = true}) async {
  final outcome = _Outcome();
  showRoutedDialog<bool>(
    tester.element(find.byType(_CounterPage)),
    location: '/song/edycja',
    barrierDismissible: barrierDismissible,
    builder: (context) => Center(child: Card(child: TextButton(
      onPressed: () => Navigator.pop(context, true),
      child: const Text('ok'),
    ))),
  ).then((value) {
    outcome.done = true;
    outcome.value = value;
  });
  await tester.pumpAndSettle();
  return outcome;
}

void _expectPageAsItWas() {
  expect(find.text('ok'), findsNothing);
  expect(find.text('count 1'), findsOneWidget);
  expect(_CounterPage.created, 1);
}

void main() {
  tearDown(() => debugBrowserHistoryBack = null);

  testWidgets('opens as a step of its own in the history, over the page as it was', (tester) async {
    final (browser, _) = await _pumpApp(tester);
    await _openDialog(tester);

    expect(find.text('ok'), findsOneWidget);
    expect(find.text('count 1', skipOffstage: false), findsOneWidget);
    expect(_CounterPage.created, 1);
    expect(browser.trail, ['/', '/song', '/song/edycja']);
  });

  testWidgets('the browser back button closes it, and only it', (tester) async {
    final (browser, _) = await _pumpApp(tester);
    int backs = 0;
    debugBrowserHistoryBack = () {
      backs++;
      browser.back();
    };
    final outcome = await _openDialog(tester);

    browser.back();
    await tester.pumpAndSettle();

    _expectPageAsItWas();
    // The app did not step back on its own as well.
    expect(backs, 0);
    expect(browser.trail, ['/', '/song']);
    expect(outcome.done, isTrue);
    expect(outcome.value, isNull);
  });

  testWidgets('closed from inside: steps back in the history, with what it was closed with', (tester) async {
    final (browser, _) = await _pumpApp(tester);
    int backs = 0;
    debugBrowserHistoryBack = () {
      backs++;
      browser.back();
    };
    final outcome = await _openDialog(tester);

    await tester.tap(find.text('ok'));
    await tester.pumpAndSettle();

    _expectPageAsItWas();
    expect(backs, 1);
    // The dialog's step was taken back, not covered by a new one.
    expect(browser.trail, ['/', '/song']);
    expect(outcome.done, isTrue);
    expect(outcome.value, isTrue);
  });

  testWidgets('closed twice at once: steps back once', (tester) async {
    final (browser, _) = await _pumpApp(tester);
    int backs = 0;
    // As in a browser: the step back comes a moment later.
    debugBrowserHistoryBack = () {
      backs++;
      Future.microtask(browser.back);
    };
    final outcome = await _openDialog(tester);

    final navigator = Navigator.of(tester.element(find.text('ok')));
    navigator.pop(true);
    navigator.pop(false);
    await tester.pumpAndSettle();

    _expectPageAsItWas();
    expect(backs, 1);
    expect(browser.location, '/song');
    expect(outcome.value, isTrue);
  });

  testWidgets('a tap outside dismisses it, as the back button does', (tester) async {
    final (browser, _) = await _pumpApp(tester);
    final outcome = await _openDialog(tester);

    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();

    _expectPageAsItWas();
    expect(browser.trail, ['/', '/song']);
    expect(outcome.done, isTrue);
    expect(outcome.value, isNull);
  });

  testWidgets('not dismissible: a tap outside leaves it open', (tester) async {
    final (browser, _) = await _pumpApp(tester);
    final outcome = await _openDialog(tester, barrierDismissible: false);

    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();

    expect(find.text('ok'), findsOneWidget);
    expect(browser.location, '/song/edycja');
    expect(outcome.done, isFalse);
  });

  testWidgets('back, then forward: the page, not the dialog that is gone', (tester) async {
    final (browser, _) = await _pumpApp(tester);
    await _openDialog(tester);

    browser.back();
    await tester.pumpAndSettle();
    browser.forward();
    await tester.pumpAndSettle();

    _expectPageAsItWas();
    expect(browser.location, '/song');
  });

  testWidgets('its address entered anew leads to the page', (tester) async {
    final (browser, _) = await _pumpApp(tester);

    await browser.open('/song/edycja');
    await tester.pumpAndSettle();

    _expectPageAsItWas();
    expect(browser.location, '/song');
  });

  testWidgets('off the web: closes as a plain dialog', (tester) async {
    final (browser, _) = await _pumpApp(tester);
    debugBrowserHistoryBack = null;
    final outcome = await _openDialog(tester);

    await tester.tap(find.text('ok'));
    await tester.pumpAndSettle();

    _expectPageAsItWas();
    expect(browser.location, '/song');
    expect(outcome.value, isTrue);
  });
}
