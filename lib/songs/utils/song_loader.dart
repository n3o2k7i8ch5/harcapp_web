import 'package:flutter/foundation.dart';
import 'package:harcapp_core/song_book/similarity/similarity.dart';
import 'package:harcapp_core/song_book/song_editor/song_raw.dart';
import 'package:harcapp_core/song_book/source/published_songs_asset.dart';

/// Co tyle strona oddaje wątek przy wczytywaniu śpiewnika — na webie
/// `compute` nie ma osobnego wątku, więc długie wczytywanie idzie kawałkami.
const Duration loadSlice = Duration(milliseconds: 12);

/// Piosenki śpiewnika apki z treści pliku `.hrcpsng`: oficjalne i niejawne,
/// w kolejności śpiewnika, zdekodowane raz — dla czytelników i dla porównań
/// w warsztacie. Zepsuta pojedyncza piosenka wypada, reszta zostaje.
///
/// Bez bazy: strona i tak trzyma cały śpiewnik w pamięci (porównania
/// w warsztacie potrzebują wszystkich piosenek naraz).
Future<List<SongRaw>> readPublishedSongs(String hrcpsng, {Duration slice = loadSlice}) async {
  final List<SongRaw> songs = [];
  final Stopwatch sw = Stopwatch()..start();
  // Płaska pętla z klamrami: DDC (web w trybie debug) kończy `for-in` bez
  // klamer z `await` w środku po pierwszym obrocie.
  for(final PublishedSongEntry entry in publishedSongEntriesOf(hrcpsng)){
    final SongRaw? song = _songRawOf(entry);
    if(song != null) songs.add(song);
    if(sw.elapsed >= slice){
      await Future<void>.delayed(Duration.zero);
      sw.reset();
    }
  }
  return songs;
}

SongRaw? _songRawOf(PublishedSongEntry entry){
  try {
    return SongRaw.fromApiRespMap(entry.id, entry.song as Map);
  } on Object catch(e, s){
    debugPrint('Pominięto piosenkę ${entry.id}: $e\n$s');
    return null;
  }
}

Future<List<SongRaw>>? _publishedSongs;

/// Śpiewnik apki dla całej strony, z assetów `harcapp_core`. Wczytywany raz,
/// przy pierwszym użyciu; nieudane wczytanie da się ponowić.
Future<List<SongRaw>> _cachedPublishedSongs() => _publishedSongs ??= () async {
  try {
    return await readPublishedSongs(await PublishedSongsAsset.bundled().load());
  } on Object {
    _publishedSongs = null;
    rethrow;
  }
}();

/// Piosenki śpiewnika apki (oficjalne i niejawne) — śpiewnik dla czytelników
/// czyta je stąd.
Future<List<SongRaw>> loadPublishedSongs() => _cachedPublishedSongs();

/// Cały śpiewnik jako indeks do porównań. Indeks dochodzi w tle (do tego
/// czasu `SimilarSongProvider.loaded` jest `false`).
Future<SimilarityIndex<SongRaw>> loadPublishedSongsSimilarityIndex() async =>
    SimilarityIndex.inSlices(await _cachedPublishedSongs(), slice: loadSlice);
