import 'dart:async';

import 'package:harcapp_core/comm_classes/sha_pref.dart';
import 'package:harcapp_core/comm_widgets/chord_shifter.dart';
import 'package:harcapp_core/song_book/displayed_song.dart';
import 'package:harcapp_core/song_book/song.dart';
import 'package:harcapp_core/song_book/song_rate.dart';
import 'package:harcapp_core/song_book/song_user_state.dart';

/// Stan użytkownika na stronie: sama transpozycja chwytów, zapamiętywana w
/// przeglądarce osobno dla każdej piosenki. Ocen strona nie ma.
final class WebSongUserStates implements SongUserStateStore{

  static String _chordShiftKey(String songId) => 'SHA_PREF_SONG_BOOK_CHORD_SHIFT_$songId';

  final StreamController<String> _changes = StreamController.broadcast(sync: true);

  @override
  SongUserState of(String songId) => SongUserState(chordShift: ShaPref.getInt(_chordShiftKey(songId), 0));

  @override
  Future<void> setRate(String songId, SongRate? rate) =>
      throw UnsupportedError('Strona nie zapisuje ocen piosenek.');

  @override
  Future<void> setChordShift(String songId, int chordShift) async {
    chordShift %= 12;
    if(chordShift == 0) await ShaPref.remove(_chordShiftKey(songId));
    else await ShaPref.setInt(_chordShiftKey(songId), chordShift);
    _changes.add(songId);
  }

  @override
  Stream<String> get changes => _changes.stream;

}

/// Stan użytkownika wszystkich piosenek na stronie.
final WebSongUserStates webSongUserStates = WebSongUserStates();

/// Piosenka śpiewnika na stronie: tylko do czytania, za to z transpozycją
/// chwytów ([webSongUserStates]).
///
/// Strona trzyma cały śpiewnik u siebie, więc piosenka wczytywana jest raz.
/// Szuka baza śpiewnika (`PublishedSongsLoader.search`).
class WebSongView{

  final Song song;

  WebSongView(this.song);

  SongHeader get header => song.header;
  SongContent get content => song.content;
  String get id => song.id;

  /// Fragment adresu: id bez przedrostka oficjalnej piosenki.
  String get slug => SongPool.official.withoutIdPrefix(id);

  /// Piosenka do pokazania; transpozycję czyta na bieżąco.
  late final DisplayedSong displayed = DisplayedSong(song, webSongUserStates);

  int get chordShift => displayed.state.chordShift;

  void shiftChordsUp() => webSongUserStates.setChordShift(id, ChordShifter.shiftToneUp(chordShift));
  void shiftChordsDown() => webSongUserStates.setChordShift(id, ChordShifter.shiftToneDown(chordShift));

}
