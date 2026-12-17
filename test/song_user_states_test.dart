import 'package:flutter_test/flutter_test.dart';
import 'package:harcapp_core/comm_classes/sha_pref.dart';
import 'package:harcapp_core/song_book/displayed_song.dart';
import 'package:harcapp_core/song_book/song.dart';
import 'package:harcapp_core/song_book/song_rate.dart';
import 'package:harcapp_core/song_book/song_user_state.dart';
import 'package:harcapp_web/song_book/song_stores.dart';

/// Stan użytkownika strony ([songUserStateStore]): klucze przeglądarki jak
/// zawsze; skasowane znika.
void main(){

  late Map<String, Object> prefs;
  final SongUserStateStore states = songUserStateStore;

  setUp((){
    prefs = {};
    ShaPref.setCustomMethodsWithMap(prefs);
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

  test('zapis: wartość w of od razu, przed końcem zapisu', () async {
    final Future<void> written = states.setChordShift('o!_ognisko', 2);
    expect(states.of('o!_ognisko').chordShift, 2);
    await written;
  });

  test('ocena: liczba 1–5 pod własnym kluczem; null kasuje zapis', () async {
    await states.setRate('o!_ognisko', SongRate.rate4);
    expect(prefs['SHA_PREF_SONG_BOOK_RATE_o!_ognisko'], 4);
    expect(states.of('o!_ognisko'), const SongUserState(rate: SongRate.rate4));

    await states.setChordShift('o!_ognisko', 2);
    expect(states.of('o!_ognisko'), const SongUserState(rate: SongRate.rate4, chordShift: 2));

    await states.setRate('o!_ognisko', null);
    expect(prefs.containsKey('SHA_PREF_SONG_BOOK_RATE_o!_ognisko'), isFalse);
    expect(states.of('o!_ognisko'), const SongUserState(chordShift: 2));
  });

  test('ocena: wartość w of od razu, przed końcem zapisu', () async {
    final Future<void> written = states.setRate('o!_ognisko', SongRate.rate2);
    expect(states.of('o!_ognisko').rate, SongRate.rate2);
    await written;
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
