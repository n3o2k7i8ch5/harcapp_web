import 'package:harcapp_core/song_book/published_songs/db/drift_published_song_store.dart';
import 'package:harcapp_core/song_book/sha_pref_song_user_state_store.dart';
import 'package:harcapp_core/song_book/song_book.dart';

/// Ocena i transpozycja chwytów na stronie, zapamiętywane w przeglądarce
/// osobno dla każdej piosenki, bez synchronizacji — pod tymi samymi
/// kluczami co zawsze. Skasowane znika z przeglądarki. Strona nie ma
/// interfejsu do oceniania, ale magazyn trzyma oceny jak każdy inny.
final ShaPrefSongUserStateStore songUserStates = ShaPrefSongUserStateStore(
  rateKey: (songId) => 'SHA_PREF_SONG_BOOK_RATE_$songId',
  chordShiftKey: (songId) => 'SHA_PREF_SONG_BOOK_CHORD_SHIFT_$songId',
  keepCleared: false,
);

Future<SongBook>? _loading;
SongBook? _loaded;

/// Śpiewnik apki dla całej strony: plik bazy z assetów `harcapp_core`
/// otwarty w pamięci przeglądarki, bez własnych piosenek, z transpozycją
/// zapamiętaną w przeglądarce ([songUserStates]). W pamięci tylko spis
/// (nagłówki); treść piosenki czyta z bazy `SongBook.open`, jak w apce.
///
/// Otwierany raz, przy pierwszym użyciu (nie przy starcie strony), i otwarty
/// do końca. Nieudane otwarcie da się ponowić.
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
