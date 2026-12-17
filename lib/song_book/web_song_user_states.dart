import 'dart:async';

import 'package:harcapp_core/comm_classes/sha_pref.dart';
import 'package:harcapp_core/song_book/song_rate.dart';
import 'package:harcapp_core/song_book/song_user_state.dart';

/// Stan użytkownika na stronie: sama transpozycja chwytów, zapamiętywana w
/// przeglądarce osobno dla każdej piosenki. Ocen strona nie ma.
final class WebSongUserStates implements SongUserStateStore{

  static String _chordShiftKey(String songId) => 'SHA_PREF_SONG_BOOK_CHORD_SHIFT_$songId';

  final StreamController<Set<String>> _changes = StreamController.broadcast(sync: true);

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
    _changes.add({songId});
  }

  @override
  Stream<Set<String>> get changes => _changes.stream;

}

/// Stan użytkownika wszystkich piosenek na stronie.
final WebSongUserStates webSongUserStates = WebSongUserStates();
