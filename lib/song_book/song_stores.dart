import 'package:harcapp_core/song_book/published_songs/db/drift_published_song_store.dart';
import 'package:harcapp_core/song_book/sha_pref_song_user_state_store.dart';
import 'package:harcapp_core/song_book/song_book.dart';
import 'package:harcapp_core/song_book/song_book_holder.dart';

// Śpiewnik strony i magazyny dla interfejsu; bez synchronizacji i własnych
// piosenek.

/// Ocena i transpozycja chwytów w przeglądarce, osobno dla piosenki, bez
/// synchronizacji i pod tymi samymi kluczami co zawsze; skasowane znika.
/// Strona nie ma UI do oceniania, ale magazyn trzyma oceny jak każdy.
final ShaPrefSongUserStateStore songUserStateStore = ShaPrefSongUserStateStore(
  rateKey: (songId) => 'SHA_PREF_SONG_BOOK_RATE_$songId',
  chordShiftKey: (songId) => 'SHA_PREF_SONG_BOOK_CHORD_SHIFT_$songId',
  keepCleared: false,
);

/// Śpiewnik strony: plik bazy z assetów `harcapp_core` w pamięci przeglądarki,
/// bez własnych piosenek, transpozycja w przeglądarce ([songUserStateStore]).
/// W pamięci tylko spis; treść czyta z bazy `SongBook.open`. Otwierany raz,
/// przy pierwszym użyciu (nie przy starcie strony), i zostaje otwarty;
/// nieudane otwarcie da się ponowić.
final SongBookHolder webSongBookHolder = SongBookHolder(_newWebSongBook);

/// Otwiera śpiewnik strony ([webSongBookHolder]); gdy już otwarty — ten sam.
Future<SongBook> openSongBook() => webSongBookHolder.open();

/// Śpiewnik strony, jeśli już otwarty; `null` — przed otwarciem.
SongBook? get songBookOrNull => webSongBookHolder.bookOrNull;

SongBook _newWebSongBook() => SongBook(
  published: DriftPublishedSongStore.bundled(),
  userStates: songUserStateStore,
);
