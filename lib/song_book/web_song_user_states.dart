import 'dart:async';

import 'package:harcapp_core/comm_classes/sha_pref.dart';
import 'package:harcapp_core/song_book/song_rate.dart';
import 'package:harcapp_core/song_book/song_user_state.dart';

/// Stan użytkownika na stronie: ocena i transpozycja chwytów, zapamiętywane
/// w przeglądarce osobno dla każdej piosenki, bez synchronizacji. Strona nie
/// ma interfejsu do oceniania, ale magazyn trzyma oceny jak każdy inny.
///
/// Umowa jak w apce: nowy stan jest w [of] od razu po wywołaniu zapisu
/// ([setRate], [setChordShift]) i wtedy też idzie do [changes]; `Future`
/// kończy się po zapisie w przeglądarce.
final class WebSongUserStates implements SongUserStateStore{

  static String _rateKey(String songId) => 'SHA_PREF_SONG_BOOK_RATE_$songId';
  static String _chordShiftKey(String songId) => 'SHA_PREF_SONG_BOOK_CHORD_SHIFT_$songId';

  final StreamController<Set<String>> _changes = StreamController.broadcast();

  @override
  SongUserState of(String songId) => SongUserState(
    rate: songRateFromInt(ShaPref.getInt(_rateKey(songId), 0)),
    chordShift: ShaPref.getInt(_chordShiftKey(songId), 0),
  );

  /// Ocena jako liczba 1–5, jak w apce ([songRateToInt]); `null` kasuje zapis.
  @override
  Future<void> setRate(String songId, SongRate? rate){
    // ShaPref ma nową wartość już po wywołaniu, przed końcem zapisu.
    final Future<void> written = rate == null?
      ShaPref.remove(_rateKey(songId)):
      ShaPref.setInt(_rateKey(songId), songRateToInt(rate));
    _changes.add({songId});
    return written;
  }

  /// Ustawia transpozycję chwytów, znormalizowaną ([normalizedChordShift]);
  /// zerowa kasuje zapis.
  @override
  Future<void> setChordShift(String songId, int chordShift){
    chordShift = normalizedChordShift(chordShift);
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
