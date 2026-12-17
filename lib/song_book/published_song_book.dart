import 'package:harcapp_core/song_book/published_songs/db/drift_published_song_store.dart';
import 'package:harcapp_core/song_book/song_book.dart';

import 'web_song_user_states.dart';

Future<SongBook>? _loading;
SongBook? _loaded;

/// Śpiewnik apki dla całej strony: plik bazy z assetów `harcapp_core`
/// otwarty w pamięci przeglądarki, bez własnych piosenek, z transpozycją
/// zapamiętaną w przeglądarce ([webSongUserStates]). W pamięci tylko spis
/// (nagłówki); treść piosenki czyta z bazy `SongBook.open`, jak w apce.
///
/// Otwierany raz, przy pierwszym użyciu (nie przy starcie strony), i otwarty
/// do końca. Nieudane otwarcie da się ponowić.
Future<SongBook> publishedSongBook() => _loading ??= () async {
  final SongBook book = SongBook(
    published: DriftPublishedSongStore.bundled(),
    userStates: webSongUserStates,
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
SongBook? get loadedPublishedSongBook => _loaded;
