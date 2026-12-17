import 'package:harcapp_core/comm_classes/sha_pref.dart';
import 'package:harcapp_core/song_book/song_rate.dart';
import 'package:harcapp_core/song_book/song_user_state.dart';

/// Stan użytkownika na stronie: ocena i transpozycja chwytów, zapamiętywane
/// w przeglądarce osobno dla każdej piosenki, bez synchronizacji. Strona nie
/// ma interfejsu do oceniania, ale magazyn trzyma oceny jak każdy inny.
final class WebSongUserStateStore implements SongUserStateStore{

  static String _rateKey(String songId) => 'SHA_PREF_SONG_BOOK_RATE_$songId';
  static String _chordShiftKey(String songId) => 'SHA_PREF_SONG_BOOK_CHORD_SHIFT_$songId';

  @override
  SongUserState of(String songId) => SongUserState(
    rate: songRateFromInt(ShaPref.getInt(_rateKey(songId), 0)),
    chordShift: ShaPref.getInt(_chordShiftKey(songId), 0),
  );

  /// Ocena jako liczba 1–5, jak w apce ([songRateToInt]); `null` kasuje zapis.
  @override
  Future<void> setRate(String songId, SongRate? rate) => rate == null?
    ShaPref.remove(_rateKey(songId)):
    ShaPref.setInt(_rateKey(songId), songRateToInt(rate));

  /// Ustawia transpozycję chwytów, znormalizowaną ([normalizedChordShift]);
  /// zerowa kasuje zapis.
  @override
  Future<void> setChordShift(String songId, int chordShift){
    chordShift = normalizedChordShift(chordShift);
    return chordShift == 0?
      ShaPref.remove(_chordShiftKey(songId)):
      ShaPref.setInt(_chordShiftKey(songId), chordShift);
  }

}

/// Stan użytkownika wszystkich piosenek na stronie.
final WebSongUserStateStore songUserStates = WebSongUserStateStore();
