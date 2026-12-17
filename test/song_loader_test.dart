import 'package:flutter_test/flutter_test.dart';
import 'package:harcapp_core/song_book/song.dart';
import 'package:harcapp_core/song_book/song_book.dart';
import 'package:harcapp_core/song_book/song_editor/song_raw.dart';
import 'package:harcapp_web/songs/utils/song_loader.dart';

Song _song(String id, String title) => Song.fromMap(id, {
  'title': title,
  'parts': [{'text': '$title — jedyny wers', 'chords': 'a', 'shift': false}],
});

/// Śpiewnik z samymi piosenkami pul — tyle, ile czyta [readPublishedSongs].
/// Bez bazy, więc test chodzi też w przeglądarce.
class _FakeSongBook extends Fake implements SongBook{
  final Map<SongPool, List<Song>> pools;
  _FakeSongBook(this.pools);
  @override
  Future<List<Song>> songs(SongPool pool) async => pools[pool]??[];
}

_FakeSongBook _book({required int official, required int hidden}) => _FakeSongBook({
  SongPool.official: [for(int i = 0; i < official; i++) _song('o!_piosenka_$i', 'Piosenka $i')],
  SongPool.hidden: [for(int i = 0; i < hidden; i++) _song('oc!_niejawna_$i', 'Niejawna $i')],
});

SongRaw _raw(Song song) => SongRaw.fromApiRespMap(song.id, song.toMap());

void main(){

  // Na VM przechodzi zawsze. Pierwszy test pilnuje błędu DDC (web w trybie
  // debug), który widać dopiero w przeglądarce:
  // `flutter test --platform chrome test/song_loader_test.dart`.
  test('wczytuje każdą piosenkę z obu pul, choć oddaje wątek po każdej', () async {
    final List<SongRaw> songs = await readPublishedSongs(_book(official: 30, hidden: 5),
        const [SongPool.official, SongPool.hidden], _raw, slice: Duration.zero);

    expect(songs.length, 35);
    expect(songs[29].id, 'o!_piosenka_29');
    expect(songs.last.title, 'Niejawna 4');
  });

  test('piosenka, której nie da się zamienić, wypada, reszta zostaje', () async {
    final List<String> ids = await readPublishedSongs(_book(official: 3, hidden: 0), const [SongPool.official],
        (song) => song.id == 'o!_piosenka_1' ? throw const FormatException('zepsuta') : song.id);

    expect(ids, ['o!_piosenka_0', 'o!_piosenka_2']);
  });

}
