import 'package:harcapp_core/song_book/published_songs/db/drift_published_song_store.dart';
import 'package:harcapp_core/song_book/sha_pref_song_user_state_store.dart';
import 'package:harcapp_core/song_book/song_book.dart';
import 'package:harcapp_core/song_book/song_book_instance.dart';

// Jedyne miejsce trzymające śpiewnik strony i magazyny piosenek dla
// interfejsu (jak `song_stores.dart` w apce). Bez synchronizacji i bez
// własnych piosenek.

/// Ocena i transpozycja chwytów w przeglądarce, osobno dla piosenki, bez
/// synchronizacji i pod tymi samymi kluczami co zawsze; skasowane znika.
/// Strona nie ma UI do oceniania, ale magazyn trzyma oceny jak każdy.
final ShaPrefSongUserStateStore songUserStateStore = ShaPrefSongUserStateStore(
  rateKey: (songId) => 'SHA_PREF_SONG_BOOK_RATE_$songId',
  chordShiftKey: (songId) => 'SHA_PREF_SONG_BOOK_CHORD_SHIFT_$songId',
  keepCleared: false,
);

final SongBookInstance _webSongBook = SongBookInstance();

/// Śpiewnik strony: plik bazy z assetów `harcapp_core` w pamięci przeglądarki,
/// bez własnych piosenek, transpozycja w przeglądarce ([songUserStateStore]).
/// W pamięci tylko spis; treść czyta z bazy `SongBook.open`. Otwierany raz,
/// przy pierwszym użyciu (nie przy starcie strony), i zostaje otwarty;
/// nieudane otwarcie da się ponowić.
Future<SongBook> openSongBook() => _webSongBook.open(_newWebSongBook);

/// [openSongBook], jeśli już otwarty — bez czekania.
SongBook? get songBookOrNull => _webSongBook.bookOrNull;

SongBook _newWebSongBook() => SongBook(
  published: DriftPublishedSongStore.bundled(),
  userStates: songUserStateStore,
);
