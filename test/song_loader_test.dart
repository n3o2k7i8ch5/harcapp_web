import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:harcapp_core/song_book/repository/song_repository.dart';
import 'package:harcapp_core/song_book/song_editor/song_raw.dart';
import 'package:harcapp_core/song_book/song_pool.dart';
import 'package:harcapp_web/songs/utils/song_loader.dart';

String _song(String title) => jsonEncode({
  'title': title,
  'parts': [{'text': '$title — jedyny wers', 'chords': 'a', 'shift': false}],
});

/// Repozytorium z samymi kodami pul — tyle, ile czyta [readPublishedSongs]. Bez
/// bazy, więc test chodzi też w przeglądarce.
class _CodesRepository implements SongRepository{
  final Map<SongPool, Map<String, String>> codes;
  _CodesRepository(this.codes);
  @override
  Future<Map<String, String>> allCodes(SongPool pool) async => codes[pool]??{};
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

_CodesRepository _repository({required int official, required int hidden}) => _CodesRepository({
  SongPool.official: {for(int i = 0; i < official; i++) 'o!_piosenka_$i': _song('Piosenka $i')},
  SongPool.hidden: {for(int i = 0; i < hidden; i++) 'oc!_niejawna_$i': _song('Niejawna $i')},
});

void main(){

  // Na VM przechodzi zawsze. Pierwszy test pilnuje błędu DDC (web w trybie
  // debug), który widać dopiero w przeglądarce:
  // `flutter test --platform chrome test/song_loader_test.dart`.
  test('wczytuje każdą piosenkę z obu pul, choć oddaje wątek po każdej', () async {
    final List<SongRaw> songs = await readPublishedSongs(_repository(official: 30, hidden: 5),
        const [SongPool.official, SongPool.hidden], SongRaw.fromApiRespMap, slice: Duration.zero);

    expect(songs.length, 35);
    expect(songs[29].id, 'o!_piosenka_29');
    expect(songs.last.title, 'Niejawna 4');
  });

  test('zepsuta piosenka wypada, reszta zostaje', () async {
    final repository = _repository(official: 3, hidden: 0);
    repository.codes[SongPool.official]!['o!_piosenka_1'] = jsonEncode({'parts': []});

    final List<SongRaw> songs = await readPublishedSongs(repository, const [SongPool.official], SongRaw.fromApiRespMap);

    expect(songs.map((s) => s.id), ['o!_piosenka_0', 'o!_piosenka_2']);
  });

}
