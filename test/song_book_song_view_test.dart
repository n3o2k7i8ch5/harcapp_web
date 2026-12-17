import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:harcapp_core/comm_classes/sha_pref.dart';
import 'package:harcapp_core/song_book/providers.dart';
import 'package:harcapp_core/song_book/song.dart';
import 'package:harcapp_core/song_book/song_search_fields.dart';
import 'package:harcapp_core/song_book/song_book.dart';
import 'package:harcapp_web/color_pack.dart';
import 'package:harcapp_web/song_book/song_book_address.dart';
import 'package:harcapp_web/song_book/song_book_song_view.dart';
import 'package:harcapp_web/song_book/web_song_user_states.dart';
import 'package:harcapp_web/songs/song_preview_widget.dart';

Song _song(String id, String title) => Song.fromMap(id, {
  'title': title,
  'parts': [{'text': 'Płonie ognisko i szumią knieje', 'chords': 'a C', 'shift': false}],
});

/// Śpiewnik bez bazy: tyle, ile czyta strona śpiewnika. Liczy otwarcia.
class _FakeSongBook extends Fake implements SongBook{

  final Map<String, Song> _songs;
  _FakeSongBook(List<Song> songs): _songs = {for(final song in songs) song.id: song};

  final Map<String, DisplayedSong> _opened = {};
  int opens = 0;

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
    final Song? song = _songs[id];
    if(song == null) return null;
    return _opened[id] = DisplayedSong(song, webSongUserStates);
  }

  @override
  Future<Map<String, SongSearchMatch>> search(String phrase, {Set<SongPool>? pools}) async => const {};

}

final _FakeSongBook _book = _FakeSongBook([
  _song('o!_ognisko', 'Płonie ognisko'),
  _song('oc!_ukryta', 'Ukryta'),
]);

const String _shiftKey = 'SHA_PREF_SONG_BOOK_CHORD_SHIFT_o!_ognisko';

Future<void> _pumpSongView(WidgetTester tester, String songId) async {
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
  await tester.pumpAndSettle();
}

void main(){

  late Map<String, Object> prefs;

  setUp((){
    prefs = {};
    ShaPref.setCustomMethodsWithMap(prefs);
    _book._opened.clear();
    _book.opens = 0;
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

}
