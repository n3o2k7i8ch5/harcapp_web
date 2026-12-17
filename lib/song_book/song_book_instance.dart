import 'package:harcapp_core/song_book/published_songs/db/drift_published_song_store.dart';
import 'package:harcapp_core/song_book/song_book.dart';
import 'package:harcapp_core/song_book/song_book_instance.dart';

import 'song_stores.dart';

// Jedyne miejsce trzymające śpiewnik strony. Interfejs bierze go
// z `song_stores.dart`.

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
