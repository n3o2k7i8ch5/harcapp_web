import 'package:harcapp_core/song_book/sha_pref_song_user_state_store.dart';

// Śpiewnik strony i magazyny piosenek dla interfejsu (jak `song_stores.dart`
// w apce). Bez synchronizacji i bez własnych piosenek.

export 'song_book_instance.dart' show openSongBook, songBookOrNull;

/// Ocena i transpozycja chwytów w przeglądarce, osobno dla piosenki, bez
/// synchronizacji i pod tymi samymi kluczami co zawsze; skasowane znika.
/// Strona nie ma UI do oceniania, ale magazyn trzyma oceny jak każdy.
final ShaPrefSongUserStateStore songUserStateStore = ShaPrefSongUserStateStore(
  rateKey: (songId) => 'SHA_PREF_SONG_BOOK_RATE_$songId',
  chordShiftKey: (songId) => 'SHA_PREF_SONG_BOOK_CHORD_SHIFT_$songId',
  keepCleared: false,
);
