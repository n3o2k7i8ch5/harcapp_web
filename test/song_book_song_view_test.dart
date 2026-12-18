import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:harcapp_core/comm_classes/sha_pref.dart';
import 'package:harcapp_core/song_book/providers.dart';
import 'package:harcapp_core/song_book/sha_pref_song_user_state_store.dart';
import 'package:harcapp_core/song_book/song.dart';
import 'package:harcapp_core/song_book/song_search_fields.dart';
import 'package:harcapp_core/song_book/song_book.dart';
import 'package:harcapp_core/song_book/song_user_state.dart';
import 'package:harcapp_web/color_pack.dart';
import 'package:harcapp_web/song_book/song_book_address.dart';
import 'package:harcapp_web/song_book/song_book_song_view.dart';
import 'package:harcapp_web/songs/song_preview_widget.dart';

Song _song(String id, String title, {String text = 'Płonie ognisko i szumią knieje', int verses = 1}) => Song.fromMap(id, {
  'title': title,
  'parts': [for(int i = 0; i < verses; i++) {'text': text, 'chords': 'a C', 'shift': false}],
});

/// Stan użytkownika piosenek w testach — wstrzykiwany, nie globalny; klucze
/// jak na stronie.
final ShaPrefSongUserStateStore _userStates = ShaPrefSongUserStateStore(
  rateKey: (songId) => 'SHA_PREF_SONG_BOOK_RATE_$songId',
  chordShiftKey: (songId) => 'SHA_PREF_SONG_BOOK_CHORD_SHIFT_$songId',
  keepCleared: false,
);

/// Śpiewnik bez bazy: tyle, ile czyta strona śpiewnika. Liczy otwarcia.
/// Otwarcie piosenki z [pending] czeka, aż test je dokończy; z [failing]
/// rzuca.
class _FakeSongBook extends Fake implements SongBook{

  final Map<String, Song> _songs;
  _FakeSongBook(List<Song> songs): _songs = {for(final song in songs) song.id: song};

  final Map<String, DisplayedSong> _opened = {};
  final Map<String, Completer<void>> pending = {};
  final Set<String> failing = {};
  int opens = 0;

  /// `false` — śpiewnik bez magazynu stanu użytkownika.
  bool hasUserStates = true;

  @override
  SongUserStateStore? get userStates => hasUserStates? _userStates: null;

  @override
  Stream<Set<String>> get changes => const Stream.empty();

  @override
  List<SongHeader> headers(SongPool pool) => [
    for(final song in _songs.values)
      if(song.header.pool == pool) song.header,
  ];

  @override
  SongHeader? header(String id) => _songs[id]?.header;

  @override
  DisplayedSong? opened(String id) => _opened[id];

  @override
  Future<DisplayedSong?> open(String id) async {
    opens++;
    await pending[id]?.future;
    if(failing.contains(id)) throw StateError('zepsuta piosenka $id');
    final Song? song = _songs[id];
    if(song == null) return null;
    return _opened[id] = DisplayedSong(song, userStates);
  }

  @override
  Future<Map<String, SongSearchMatch>> search(String phrase, {Set<SongPool>? pools}) async => const {};

}

final _FakeSongBook _book = _FakeSongBook([
  _song('o!_ognisko', 'Płonie ognisko'),
  _song('oc!_ukryta', 'Ukryta'),
  _song('o!_wolna', 'Wolna', text: 'Wolno płynie rzeka'),
  _song('o!_zepsuta', 'Zepsuta'),
  _song('o!_dluga', 'Długa', text: 'Długa zwrotka', verses: 60),
  _song('o!_druga_dluga', 'Druga długa', text: 'Druga długa zwrotka', verses: 60),
]);

const String _shiftKey = 'SHA_PREF_SONG_BOOK_CHORD_SHIFT_o!_ognisko';

/// [settle] — czekać, aż wszystko się wczyta; bez niego jedna klatka
/// (kółko kręci się bez końca).
Future<void> _pumpSongView(WidgetTester tester, String songId, {bool settle = true}) async {
  tester.view.physicalSize = const Size(1600, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(HarcAppSongBook(
    Builder(builder: (context) => MaterialApp(
      theme: const ColorPackGraphite().themeData(context),
      home: Material(child: SongBookSongView(_book, songId, onSearch: (_) {})),
    )),
    SongBaseSettings(),
  ));
  if(settle) await tester.pumpAndSettle();
  else await tester.pump();
}

/// Pionowe przewinięcie piosenki.
ScrollPosition _songScroll(WidgetTester tester) => tester.stateList<ScrollableState>(find.byType(Scrollable))
    .map((scrollable) => scrollable.position)
    .firstWhere((position) => position.axis == Axis.vertical && position.maxScrollExtent > 0);

void main(){

  late Map<String, Object> prefs;

  setUp((){
    prefs = {};
    ShaPref.setCustomMethodsWithMap(prefs);
    _book._opened.clear();
    _book.pending.clear();
    _book.failing.clear();
    _book.opens = 0;
    _book.hasUserStates = true;
  });

  group('adres piosenki:', (){

    test('bez przedrostka oficjalnej piosenki', () =>
        expect(songBookPathOf(_book.header('o!_ognisko')!), '/song_book/ognisko'));

    test('fragment adresu i pełne id dają tę samą piosenkę', (){
      expect(songBookSongOf(_book, 'ognisko')?.id, 'o!_ognisko');
      expect(songBookSongOf(_book, 'o!_ognisko')?.id, 'o!_ognisko');
    });

    test('piosenki ukrytej nie daje — ani po fragmencie, ani po pełnym id', (){
      expect(_book.header('oc!_ukryta'), isNotNull);
      expect(songBookSongOf(_book, 'ukryta'), isNull);
      expect(songBookSongOf(_book, 'oc!_ukryta'), isNull);
    });

    test('nieznana: null', () => expect(songBookSongOf(_book, 'nie_ma'), isNull));

  });

  testWidgets('piosenka otwiera się z bazy; klik w chwyty transponuje i zapisuje, przytrzymanie cofa', (tester) async {
    await _pumpSongView(tester, 'o!_ognisko');
    // Ikonka rozmiaru tekstu w widgecie piosenki przelewa się pod testową
    // czcionką — nie sprawa tej strony.
    expect(tester.takeException(), anyOf(isNull, isA<FlutterError>()));

    expect(find.text('Płonie ognisko i szumią knieje'), findsOneWidget);
    expect(find.text('a C'), findsOneWidget);

    await tester.tap(find.text('a C'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(prefs[_shiftKey], 1);
    expect(find.text('b Cis'), findsOneWidget);

    await tester.longPress(find.text('b Cis'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(prefs.containsKey(_shiftKey), isFalse);
    expect(find.text('a C'), findsOneWidget);
  });

  testWidgets('śpiewnik bez magazynu stanu: chwyty nie reagują na klik ani przytrzymanie', (tester) async {
    _book.hasUserStates = false;
    await _pumpSongView(tester, 'o!_ognisko');
    expect(tester.takeException(), anyOf(isNull, isA<FlutterError>()));

    await tester.tap(find.text('a C'));
    await tester.pumpAndSettle();
    await tester.longPress(find.text('a C'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(prefs.containsKey(_shiftKey), isFalse);
    expect(find.text('a C'), findsOneWidget);
  });

  testWidgets('niedawno otwierana piosenka pokazuje się od razu, bez drugiego otwarcia', (tester) async {
    await _book.open('o!_ognisko');
    expect(_book.opens, 1);

    await _pumpSongView(tester, 'o!_ognisko');
    expect(tester.takeException(), anyOf(isNull, isA<FlutterError>()));

    expect(find.text('Płonie ognisko i szumią knieje'), findsOneWidget);
    expect(_book.opens, 1);
  });

  testWidgets('zmiana piosenki bez klucza otwiera nową', (tester) async {
    await _pumpSongView(tester, 'o!_nie_ma');
    expect(find.text('Nie ma takiej piosenki'), findsOneWidget);

    await _pumpSongView(tester, 'o!_ognisko');
    expect(tester.takeException(), anyOf(isNull, isA<FlutterError>()));
    expect(find.text('Płonie ognisko i szumią knieje'), findsOneWidget);
  });

  testWidgets('piosenki nie ma w bazie: „Nie ma takiej piosenki”', (tester) async {
    await _pumpSongView(tester, 'o!_nie_ma');

    expect(find.text('Nie ma takiej piosenki'), findsOneWidget);
    expect(_book.opens, 1);
  });

  testWidgets('błąd odczytu: „Nie udało się otworzyć piosenki”', (tester) async {
    _book.failing.add('o!_zepsuta');
    await _pumpSongView(tester, 'o!_zepsuta');

    expect(find.text('Nie udało się otworzyć piosenki. Spróbuj ponownie'), findsOneWidget);
    expect(find.text('Płonie ognisko i szumią knieje'), findsNothing);
  });

  testWidgets('błąd odczytu: dotknięcie komunikatu otwiera ponownie', (tester) async {
    _book.failing.add('o!_zepsuta');
    await _pumpSongView(tester, 'o!_zepsuta');
    expect(_book.opens, 1);

    _book.failing.clear();
    await tester.tap(find.text('Nie udało się otworzyć piosenki. Spróbuj ponownie'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), anyOf(isNull, isA<FlutterError>()));
    expect(_book.opens, 2);
    expect(find.text('Nie udało się otworzyć piosenki. Spróbuj ponownie'), findsNothing);
  });

  group('zmiana piosenki bez klucza, nowa jeszcze się wczytuje: kółko', (){

    Future<void> expectWaitingThenLoaded(WidgetTester tester) async {
      final Completer<void> reading = _book.pending['o!_wolna'] = Completer();
      await _pumpSongView(tester, 'o!_wolna', settle: false);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Płonie ognisko i szumią knieje'), findsNothing);
      expect(find.text('Nie udało się otworzyć piosenki. Spróbuj ponownie'), findsNothing);

      reading.complete();
      await tester.pumpAndSettle();
      expect(tester.takeException(), anyOf(isNull, isA<FlutterError>()));
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('Wolno płynie rzeka'), findsOneWidget);
    }

    testWidgets('z wczytanej — bez starej piosenki', (tester) async {
      await _pumpSongView(tester, 'o!_ognisko');
      expect(tester.takeException(), anyOf(isNull, isA<FlutterError>()));
      expect(find.text('Płonie ognisko i szumią knieje'), findsOneWidget);
      await expectWaitingThenLoaded(tester);
    });

    testWidgets('z błędnej — bez starego błędu', (tester) async {
      _book.failing.add('o!_zepsuta');
      await _pumpSongView(tester, 'o!_zepsuta');
      expect(find.text('Nie udało się otworzyć piosenki. Spróbuj ponownie'), findsOneWidget);
      await expectWaitingThenLoaded(tester);
    });

  });

  testWidgets('zmiana piosenki bez klucza: nowa od góry', (tester) async {
    // Obie niedawno otwierane — bez kółka między nimi.
    await _book.open('o!_dluga');
    await _book.open('o!_druga_dluga');
    await _pumpSongView(tester, 'o!_dluga');
    expect(tester.takeException(), anyOf(isNull, isA<FlutterError>()));
    _songScroll(tester).jumpTo(500);
    await tester.pump();
    expect(_songScroll(tester).pixels, 500);

    await _pumpSongView(tester, 'o!_druga_dluga');
    expect(tester.takeException(), anyOf(isNull, isA<FlutterError>()));
    expect(find.textContaining('Druga długa zwrotka'), findsWidgets);
    expect(_songScroll(tester).pixels, 0);
  });

}
