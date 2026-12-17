import 'package:harcapp_core/song_book/published_songs/db/drift_published_song_store.dart';
import 'package:harcapp_core/song_book/sha_pref_song_user_state_store.dart';
import 'package:harcapp_core/song_book/song_book.dart';

/// Ocena i transpozycja chwytów w przeglądarce, osobno dla piosenki, bez
/// synchronizacji i pod tymi samymi kluczami co zawsze; skasowane znika.
/// Strona nie ma UI do oceniania, ale magazyn trzyma oceny jak każdy.
final ShaPrefSongUserStateStore songUserStates = ShaPrefSongUserStateStore(
  rateKey: (songId) => 'SHA_PREF_SONG_BOOK_RATE_$songId',
  chordShiftKey: (songId) => 'SHA_PREF_SONG_BOOK_CHORD_SHIFT_$songId',
  keepCleared: false,
);

Future<SongBook>? _loading;
SongBook? _loaded;

/// Śpiewnik strony: plik bazy z assetów `harcapp_core` w pamięci przeglądarki,
/// bez własnych piosenek, transpozycja w przeglądarce ([songUserStates]).
/// W pamięci tylko spis; treść czyta z bazy `SongBook.open`. Otwierany raz,
/// przy pierwszym użyciu (nie przy starcie strony), i zostaje otwarty;
/// nieudane otwarcie da się ponowić.
Future<SongBook> publishedSongBook() => _loading ??= () async {
  final SongBook book = SongBook(
    published: DriftPublishedSongStore.bundled(),
    userStates: songUserStates,
  );
  try {
    await book.load();
    return _loaded = book;
  } on Object {
    _loading = null;
    await book.close();
    rethrow;
  }
}();

/// [publishedSongBook], jeśli już wczytany — bez czekania.
SongBook? loadedPublishedSongBook() => _loaded;
