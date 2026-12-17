import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:harcapp_web/songs/part_editor_panels.dart';
import 'package:harcapp_core/chords/widgets/chord_browser.dart';
import 'package:harcapp_core/chords/widgets/chord_tile.dart';
import 'package:harcapp_core/chords/widgets/playable_fretboard.dart';
import 'package:go_router/go_router.dart';
import 'package:harcapp_web/color_pack.dart';
import 'package:harcapp_core/song_book/song_editor/providers.dart';
import 'package:harcapp_core/song_book/song_editor/song_draft.dart';
import 'package:harcapp_web/common/routed_dialog/browser_history.dart';
import 'package:harcapp_web/common/routed_dialog/routed_dialog.dart';
import 'package:harcapp_web/songs/providers.dart';
import 'package:harcapp_web/songs/song_address.dart';
import 'package:harcapp_web/songs/song_part_editor.dart';
import 'package:harcapp_web/songs/part_chord_player.dart';
import 'package:harcapp_core/song_book/providers.dart';
import 'package:harcapp_web/songs/song_preview_widget.dart';
import 'package:flutter_material_design_icons/flutter_material_design_icons.dart';
import 'package:harcapp_core/song_book/song_element.dart';
import 'package:oktoast/oktoast.dart';
import 'package:provider/provider.dart';

import 'support/fake_browser.dart';

SongDraft _song(String id, String title) => SongDraft.empty(id: id)..title = title;

/// Warsztat w miniaturze: lista do wybierania, pokazana piosenka i jej
/// usuwanie — tak, jak robi to prawdziwy, ale bez reszty strony.
class _Workshop extends StatefulWidget {
  final String? workshopSongKey;
  const _Workshop(this.workshopSongKey);

  static int created = 0;

  @override
  State<_Workshop> createState() => _WorkshopState();
}

class _WorkshopState extends State<_Workshop> {
  @override
  void initState() {
    super.initState();
    _Workshop.created++;
  }

  void _delete(SongDraft song) => changeWorkshopSongs(context, (workshop) => workshop.remove(song));

  @override
  Widget build(BuildContext context) => SongFromAddress(
    workshopSongKey: widget.workshopSongKey,
    child: Scaffold(
      body: Consumer3<WorkshopSongsProvider, SongPreviewProvider, CurrentItemProvider>(
        builder: (context, all, preview, current, _) => Column(children: [
          for (final song in all.songs) ...[
            TextButton(onPressed: () => openSong(context, song), child: Text('pick ${song.title}')),
            TextButton(onPressed: () => _delete(song), child: Text('del ${song.title}')),
          ],
          Text(preview.showSong ? 'shown ${current.song.title}' : 'shown none'),
          TextButton(onPressed: () => _delete(current.song), child: const Text('delete')),
        ]),
      ),
    ),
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
          // Jak w aplikacji: z piosenką i bez — ta sama strona.
          GoRoute(
            path: pathSong,
            pageBuilder: (context, state) => const NoTransitionPage(key: songWorkshopPageKey, child: _Workshop(null)),
          ),
          GoRoute(
            path: pathSongItem,
            pageBuilder: (context, state) => NoTransitionPage(
              key: songWorkshopPageKey,
              child: _Workshop(state.pathParameters[workshopSongKeyParam]),
            ),
            routes: [routedDialogRoute(path: pathSongPartEditor, parentNavigatorKey: rootKey, dialogAt: songPartEditorDialogAt)],
          ),
        ],
      ),
    ],
  );
}

late SongDraft a, b, c;
late WorkshopSongsProvider all;

Future<(FakeBrowser, GoRouter)> _pumpApp(WidgetTester tester) async {
  _Workshop.created = 0;
  a = _song('o!_a', 'A');
  b = _song('o!_b', 'B')
    ..refrenPart = SongPart.from(SongElement('ref', '', true))
    ..songParts = [];
  b.songParts.addAll([
    SongPart.from(SongElement('pierwsza', '', false)),
    SongPart(b.refrenPart.element, false),
    SongPart.from(SongElement('druga', '', false)),
  ]);
  c = _song('o!_c', 'C');
  all = WorkshopSongsProvider([a, b, c]);

  final browser = FakeBrowser(tester);
  debugBrowserHistoryBack = browser.back;
  final router = _router();
  addTearDown(router.dispose);

  await tester.pumpWidget(HarcAppSongBook(MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: all),
      ChangeNotifierProvider(create: (_) => CurrentItemProvider(song: SongDraft.empty())),
      ChangeNotifierProvider(create: (_) => SongPreviewProvider()),
      ChangeNotifierProvider(create: (_) => PartEditorPanelsProvider()),
      ChangeNotifierProvider(create: (_) => BindTitleFileNameProvider()),
      ChangeNotifierProvider(create: (_) => SongEditorPanelProvider()),
      ChangeNotifierProvider(create: (_) => TagsProvider([])),
      ChangeNotifierProvider(create: (_) => RefrenPartProvider()),
      ChangeNotifierProvider(create: (_) => RefrenEnabProvider(true)),
    ],
    // Z motywem aplikacji: komunikat warsztatu bierze z niego kolory.
    child: Builder(builder: (context) => OKToast(child: MaterialApp.router(
      theme: ColorPackGraphite().themeData(context),
      routerConfig: router,
    ))),
  ), SongBaseSettings()));
  await tester.pumpAndSettle();
  return (browser, router);
}

String _at(SongDraft song) => songLocation(all.keyOf(song)!);

void main() {
  tearDown(() => debugBrowserHistoryBack = null);

  testWidgets('the address of a song shows it, also when entered anew', (tester) async {
    final (browser, _) = await _pumpApp(tester);

    await browser.open(_at(b));
    await tester.pumpAndSettle();

    expect(find.text('shown B'), findsOneWidget);
    expect(browser.location, _at(b));
  });

  testWidgets('picking a song is a step in the history; back and forward walk through the songs', (tester) async {
    final (browser, router) = await _pumpApp(tester);
    router.go(pathSong);
    await tester.pumpAndSettle();
    expect(find.text('shown none'), findsOneWidget);

    await tester.tap(find.text('pick A'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('pick B'));
    await tester.pumpAndSettle();
    expect(find.text('shown B'), findsOneWidget);
    expect(browser.trail, ['/', pathSong, _at(a), _at(b)]);

    browser.back();
    await tester.pumpAndSettle();
    expect(find.text('shown A'), findsOneWidget);

    browser.back();
    await tester.pumpAndSettle();
    expect(find.text('shown none'), findsOneWidget);

    browser.forward();
    await tester.pumpAndSettle();
    expect(find.text('shown A'), findsOneWidget);

    // Wciąż ta sama strona — wybór piosenki nie buduje warsztatu od nowa.
    expect(_Workshop.created, 1);
  });

  testWidgets('picking the song already shown shows it anew, without a step in the history', (tester) async {
    final (browser, _) = await _pumpApp(tester);
    await browser.open(_at(a));
    await tester.pumpAndSettle();

    // Zmiana spoza edytora (np. kod piosenki): edytor ma ją zobaczyć.
    a.title = 'A2';
    final context = tester.element(find.byType(_Workshop));
    openSong(context, a);
    await tester.pumpAndSettle();

    final current = Provider.of<CurrentItemProvider>(context, listen: false);
    expect(current.titleController.text, 'A2');
    expect(browser.trail, ['/', _at(a)]);
  });

  testWidgets('deleting the shown song shows the next one in place of it in the history', (tester) async {
    final (browser, _) = await _pumpApp(tester);
    await browser.open(_at(a));
    await tester.pumpAndSettle();
    await tester.tap(find.text('pick B'));
    await tester.pumpAndSettle();
    final atB = _at(b);

    await tester.tap(find.text('delete'));
    await tester.pumpAndSettle();

    expect(find.text('shown C'), findsOneWidget);
    expect(browser.trail, ['/', _at(a), _at(c)]);
    expect(browser.trail, isNot(contains(atB)));
  });

  testWidgets('deleting the last song leaves the workshop without a song, in place of it in the history', (tester) async {
    final (browser, _) = await _pumpApp(tester);
    all.removeAll([a, b]);
    await browser.open(_at(c));
    await tester.pumpAndSettle();

    await tester.tap(find.text('delete'));
    await tester.pumpAndSettle();

    expect(find.text('shown none'), findsOneWidget);
    expect(browser.trail, ['/', pathSong]);
  });

  testWidgets('an address of a song not in the workshop: no song, the address goes, a word why', (tester) async {
    final (browser, _) = await _pumpApp(tester);

    await browser.open(songLocation('nie-ma-takiej-piosenki'));
    await tester.pumpAndSettle();

    expect(find.text('shown none'), findsOneWidget);
    expect(browser.trail, ['/', pathSong]);
    expect(find.text(SongFromAddress.unknownSongMessage), findsOneWidget);
    // Komunikat znika sam.
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
  });

  testWidgets('a verse editor opened from the workshop: over the song, back returns to the song', (tester) async {
    final (browser, _) = await _pumpApp(tester);
    await browser.open(_at(b));
    await tester.pumpAndSettle();

    openRoutedDialog(tester.element(find.byType(_Workshop)), songPartEditorLocation(all.keyOf(b)!, verseNumber: 2));
    await tester.pumpAndSettle();
    expect(find.text('Zwrotka 2'), findsOneWidget);
    expect(browser.location, '${_at(b)}/edycja/2');

    browser.back();
    await tester.pumpAndSettle();
    expect(find.text('Zwrotka 2'), findsNothing);
    expect(find.text('shown B'), findsOneWidget);
    expect(browser.location, _at(b));
    expect(_Workshop.created, 1);
  });

  testWidgets('a verse editor entered anew: the verse of its number, the check keeps the changes', (tester) async {
    final (browser, _) = await _pumpApp(tester);

    // The refrain in between is not counted: verse 2 is the third part.
    await browser.open(songPartEditorLocation(all.keyOf(b)!, verseNumber: 2));
    await tester.pumpAndSettle();
    expect(find.text('Zwrotka 2'), findsOneWidget);
    expect(find.text('shown B', skipOffstage: false), findsOneWidget);
    expect(find.text('druga'), findsOneWidget);

    await tester.enterText(find.text('druga'), 'druga zmieniona');
    await tester.tap(find.byIcon(MdiIcons.check));
    await tester.pumpAndSettle();

    expect(find.text('Zwrotka 2'), findsNothing);
    expect(b.songParts[2].getText(), 'druga zmieniona');
    expect(all.revisionOf(b), 1, reason: 'the workshop saves it');
    expect(browser.trail, ['/', _at(b)]);
  });

  testWidgets('back in the verse editor drops the changes', (tester) async {
    final (browser, _) = await _pumpApp(tester);
    await browser.open(songPartEditorLocation(all.keyOf(b)!, verseNumber: 1));
    await tester.pumpAndSettle();

    await tester.enterText(find.text('pierwsza'), 'inna');
    browser.back();
    await tester.pumpAndSettle();

    expect(b.songParts[0].getText(), 'pierwsza');
    expect(all.revisionOf(b), 0);
  });

  testWidgets('the refrain editor has its own address', (tester) async {
    final (browser, _) = await _pumpApp(tester);
    await browser.open(songPartEditorLocation(all.keyOf(b)!));
    await tester.pumpAndSettle();

    expect(find.text('Refren'), findsOneWidget);
    expect(find.text('ref'), findsOneWidget);
    expect(browser.location, '${_at(b)}/edycja/refren');
  });

  testWidgets('a verse that is not there leads to the song', (tester) async {
    final (browser, _) = await _pumpApp(tester);
    await browser.open('${_at(b)}/edycja/3');
    await tester.pumpAndSettle();

    expect(find.textContaining('Zwrotka'), findsNothing);
    expect(find.text('shown B'), findsOneWidget);
    expect(browser.location, _at(b));
  });

  testWidgets('a verse of a song not in the workshop leads to the workshop without a song', (tester) async {
    final (browser, _) = await _pumpApp(tester);
    await browser.open('${songLocation('nie-ma-takiej-piosenki')}/edycja/1');
    await tester.pumpAndSettle();

    expect(find.textContaining('Zwrotka'), findsNothing);
    expect(find.text('shown none'), findsOneWidget);
    expect(browser.location, pathSong);
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
  });

  testWidgets('the pick button slides the chord player of the part in and out', (tester) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final (browser, _) = await _pumpApp(tester);
    b.songParts[0].chords = 'a C';
    await browser.open(songPartEditorLocation(all.keyOf(b)!, verseNumber: 1));
    await tester.pumpAndSettle();
    expect(find.byType(PartChordPlayer), findsNothing);

    await tester.tap(find.byIcon(MdiIcons.guitarPickOutline));
    await tester.pumpAndSettle();
    expect(find.byType(PartChordPlayer), findsOneWidget);

    String onFretboard() => tester.widget<PlayableFretboard>(find.byType(PlayableFretboard)).variants.first.name;
    // How strongly each chord of the strip is marked.
    List<double> stripMarks() => [
      for (final o in tester.widgetList<AnimatedOpacity>(find.descendant(of: find.descendant(of: find.byType(PartChordPlayer), matching: find.byType(ChordTile)), matching: find.byType(AnimatedOpacity))))
        o.opacity,
    ];
    expect(onFretboard(), 'a');
    expect(stripMarks(), [1, 0]);

    // Every chord, in a window under the song's chords.
    expect(find.byType(ChordBrowser), findsNothing);
    await tester.tap(find.byTooltip('Wszystkie chwyty'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(ChordBrowser), findsOneWidget);

    // A chord from there goes on the fretboard; the strip has none marked.
    await tester.tap(find.text('C7'));
    await tester.pumpAndSettle();
    expect(onFretboard(), 'C7');
    expect(stripMarks(), [0, 0]);

    // And a chord of the strip takes it back.
    await tester.tap(find.text('a'));
    await tester.pumpAndSettle();
    expect(onFretboard(), 'a');
    expect(stripMarks(), [1, 0]);

    await tester.tap(find.byTooltip('Schowaj wszystkie chwyty'));
    await tester.pumpAndSettle();
    expect(find.byType(ChordBrowser), findsNothing);

    await tester.tap(find.byTooltip('Schowaj gryf'));
    await tester.pumpAndSettle();
    expect(find.byType(PartChordPlayer), findsNothing);
  });

  testWidgets('deleting the song last shown, after back to the workshop without a song: no song opens', (tester) async {
    final (browser, router) = await _pumpApp(tester);
    router.go(pathSong);
    await tester.pumpAndSettle();
    await tester.tap(find.text('pick A'));
    await tester.pumpAndSettle();
    browser.back();
    await tester.pumpAndSettle();
    expect(find.text('shown none'), findsOneWidget);

    await tester.tap(find.text('del A'));
    await tester.pumpAndSettle();

    expect(find.text('shown none'), findsOneWidget);
    expect(browser.location, pathSong);
  });

  testWidgets('clearing the workshop leaves it without a song, in place of the shown one', (tester) async {
    final (browser, _) = await _pumpApp(tester);
    await browser.open(_at(b));
    await tester.pumpAndSettle();

    changeWorkshopSongs(tester.element(find.byType(_Workshop)), (workshop) => workshop.clear());
    await tester.pumpAndSettle();

    expect(find.text('shown none'), findsOneWidget);
    expect(browser.trail, ['/', pathSong]);
  });
}
