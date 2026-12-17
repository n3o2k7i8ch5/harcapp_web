import 'package:flutter/foundation.dart';
import 'package:harcapp_core/song_book/published_songs/published_song_store.dart';
import 'package:harcapp_core/song_book/similarity/similarity.dart';
import 'package:harcapp_core/song_book/song.dart';
import 'package:harcapp_core/song_book/song_book.dart';
import 'package:harcapp_core/song_book/song_reading.dart';

/// Co tyle strona oddaje wątek przy wczytywaniu śpiewnika — na webie
/// `compute` nie ma osobnego wątku, więc długie wczytywanie idzie kawałkami.
const Duration loadSlice = Duration(milliseconds: 12);

/// Piosenki z [pools] w [book], w kolejności śpiewnika, każda zamieniona
/// przez [entryOf]. Piosenka, której [entryOf] nie zamieni, wypada, reszta
/// zostaje.
Future<List<T>> readPublishedSongs<T>(
    SongBook book,
    List<SongPool> pools,
    T Function(Song song) entryOf,
    {Duration slice = loadSlice}) async {
  final List<T> entries = [];
  final Stopwatch sw = Stopwatch()..start();
  for(final SongPool pool in pools){
    final List<Song> songs = await book.songs(pool);
    // Płaska pętla z klamrami: DDC (web w trybie debug) kończy `for-in` bez
    // klamer z `await` w środku po pierwszym obrocie.
    for(final Song song in songs){
      final T? entry = _entryOf(song, entryOf);
      if(entry != null) entries.add(entry);
      if(sw.elapsed >= slice){
        await Future<void>.delayed(Duration.zero);
        sw.reset();
      }
    }
  }
  return entries;
}

T? _entryOf<T>(Song song, T Function(Song song) entryOf){
  try {
    return entryOf(song);
  } on Object catch(e, s){
    debugPrint('Pominięto piosenkę ${song.id}: $e\n$s');
    return null;
  }
}

Future<SongBook>? _songBook;

/// Śpiewnik apki dla całej strony: plik bazy z assetów `harcapp_core`
/// otwarty w pamięci przeglądarki, bez własnych piosenek. Otwierany raz,
/// przy pierwszym użyciu, i otwarty do końca — śpiewnik dla czytelników
/// w nim szuka. Nieudane otwarcie da się ponowić.
Future<SongBook> publishedSongBook() => _songBook ??= () async {
  final SongBook book = SongBook(published: PublishedSongStore.bundled());
  try {
    await book.load();
    return book;
  } on Object {
    _songBook = null;
    await book.close();
    rethrow;
  }
}();

/// Cały śpiewnik apki (oficjalne i niejawne) jako indeks do porównań:
/// nagłówki z odciskami. Treść każdej piosenki żyje tylko na czas liczenia
/// odcisku — trzymać jej dla ~2,8 tys. piosenek nie ma po co, a do podglądu
/// czyta ją z bazy [publishedSongReading]. Indeks dochodzi w tle (do tego
/// czasu `SimilarSongProvider.loaded` jest `false`).
Future<SimilarityIndex<SongHeader>> loadPublishedSongsSimilarityIndex() async {
  final List<SimilarityEntry<SongHeader>> entries = await readPublishedSongs(
    await publishedSongBook(),
    const [SongPool.official, SongPool.hidden],
    publishedSongSimilarityEntry,
  );
  return SimilarityIndex.inSlices(entries, slice: loadSlice);
}

/// Piosenka śpiewnika jako wpis indeksu podobnych: sam nagłówek i odcisk.
SimilarityEntry<SongHeader> publishedSongSimilarityEntry(Song song) =>
    (song: song.header, profile: SongSimilarityProfile.of(song));

/// Pełna piosenka śpiewnika apki do podglądu porównania — z bazy, dopiero gdy
/// ktoś ją otworzy. `null`, gdy w bazie jej nie ma.
Future<SongReading?> publishedSongReading(SongHeader header) async {
  final Song? song = await (await publishedSongBook()).song(header.id);
  return song == null? null: SongReading(header, song.content);
}
