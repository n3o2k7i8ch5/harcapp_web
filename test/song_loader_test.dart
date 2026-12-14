import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:harcapp_core/song_book/song_editor/song_raw.dart';
import 'package:harcapp_web/songs/utils/song_loader.dart';

Map _song(String title) => {
  'title': title,
  'parts': [{'text': '$title — jedyny wers', 'chords': 'a', 'shift': false}],
};

Map<String, Map> _section(String prefix, String title, int count) => {
  for(int i = 0; i < count; i++) '$prefix$i': {'song': _song('$title $i'), 'index': i},
};

String _file({required int official, required int hidden}) => jsonEncode({
  'official': _section('o!_piosenka_', 'Piosenka', official),
  'conf': _section('oc!_niejawna_', 'Niejawna', hidden),
});

void main(){

  // Na VM przechodzi zawsze. Pierwszy test pilnuje błędu DDC (web w trybie
  // debug), który widać dopiero w przeglądarce:
  // `flutter test --platform chrome test/song_loader_test.dart`.
  test('wczytuje każdą piosenkę z obu pul, choć oddaje wątek po każdej', () async {
    final List<SongRaw> songs = await readPublishedSongs(_file(official: 30, hidden: 5), slice: Duration.zero);

    expect(songs.length, 35);
    expect(songs[29].id, 'o!_piosenka_29');
    expect(songs.last.title, 'Niejawna 4');
  });

  test('zepsuta piosenka wypada, reszta zostaje', () async {
    final Map file = jsonDecode(_file(official: 3, hidden: 0));
    file['official']['o!_piosenka_1']['song'] = {'parts': []};

    final List<SongRaw> songs = await readPublishedSongs(jsonEncode(file));

    expect(songs.map((s) => s.id), ['o!_piosenka_0', 'o!_piosenka_2']);
  });

}
