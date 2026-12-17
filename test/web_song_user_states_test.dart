import 'package:flutter_test/flutter_test.dart';
import 'package:harcapp_core/comm_classes/sha_pref.dart';
import 'package:harcapp_core/song_book/displayed_song.dart';
import 'package:harcapp_core/song_book/song.dart';
import 'package:harcapp_core/song_book/song_user_state.dart';
import 'package:harcapp_web/song_book/web_song_user_states.dart';

void main(){

  late Map<String, Object> prefs;
  late WebSongUserStates states;

  setUp((){
    prefs = {};
    ShaPref.setCustomMethodsWithMap(prefs);
    states = WebSongUserStates();
  });

  test('transpozycja pod tym samym kluczem przeglądarki co wcześniej', () async {
    prefs['SHA_PREF_SONG_BOOK_CHORD_SHIFT_o!_ognisko'] = 3;
    expect(states.of('o!_ognisko'), const SongUserState(chordShift: 3));

    await states.setChordShift('o!_ognisko', 5);
    expect(prefs['SHA_PREF_SONG_BOOK_CHORD_SHIFT_o!_ognisko'], 5);
  });

  test('transpozycja modulo 12; zero kasuje zapis', () async {
    await states.setChordShift('o!_ognisko', 13);
    expect(states.of('o!_ognisko').chordShift, 1);

    await states.setChordShift('o!_ognisko', -12);
    expect(prefs, isEmpty);
    expect(states.of('o!_ognisko'), SongUserState.none);
  });

  test('zapis ogłasza id piosenki', () async {
    final List<Set<String>> changed = [];
    states.changes.listen(changed.add);
    await states.setChordShift('o!_ognisko', 2);
    expect(changed, [{'o!_ognisko'}]);
  });

  test('ocen strona nie zapisuje', (){
    expect(() => states.setRate('o!_ognisko', null), throwsUnsupportedError);
  });

  test('otwarta piosenka pokazuje chwyty po transpozycji, bez otwierania od nowa', () async {
    final DisplayedSong song = DisplayedSong(Song.fromMap('o!_ognisko', {
      'title': 'Płonie ognisko',
      'parts': [{'text': 'Płonie ognisko\ni szumią knieje', 'chords': 'a C\nG a', 'shift': false}],
    }), states);
    expect(song.chords, 'a C\nG a');

    await states.setChordShift(song.id, 1);
    expect(song.chords, 'b Cis\nGis b');
  });

}
