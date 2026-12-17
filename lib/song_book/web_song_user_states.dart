import 'dart:async';

import 'package:harcapp_core/comm_classes/sha_pref.dart';
import 'package:harcapp_core/song_book/song_user_state.dart';

/// Stan użytkownika na stronie: sama transpozycja chwytów, zapamiętywana w
/// przeglądarce osobno dla każdej piosenki. Ocen strona nie ma, więc to
/// tylko [SongUserStateReader] z własnym zapisem transpozycji.
///
/// Umowa jak w apce: nowa transpozycja jest w [of] od razu po wywołaniu
/// [setChordShift] i wtedy też idzie do [changes]; `Future` kończy się po
/// zapisie w przeglądarce.
final class WebSongUserStates implements SongUserStateReader{

  static String _chordShiftKey(String songId) => 'SHA_PREF_SONG_BOOK_CHORD_SHIFT_$songId';

  final StreamController<Set<String>> _changes = StreamController.broadcast();

  @override
  SongUserState of(String songId) => SongUserState(chordShift: ShaPref.getInt(_chordShiftKey(songId), 0));

  /// Ustawia transpozycję chwytów, znormalizowaną ([normalizedChordShift]);
  /// zerowa kasuje zapis.
  Future<void> setChordShift(String songId, int chordShift){
    chordShift = normalizedChordShift(chordShift);
    // ShaPref ma nową wartość już po wywołaniu, przed końcem zapisu.
    final Future<void> written = chordShift == 0?
      ShaPref.remove(_chordShiftKey(songId)):
      ShaPref.setInt(_chordShiftKey(songId), chordShift);
    _changes.add({songId});
    return written;
  }

  @override
  Stream<Set<String>> get changes => _changes.stream;

}

/// Stan użytkownika wszystkich piosenek na stronie.
final WebSongUserStates webSongUserStates = WebSongUserStates();
