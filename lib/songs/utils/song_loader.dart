import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:harcapp_core/song_book/legacy_song_map.dart';
import 'package:harcapp_core/song_book/parse_song.dart';
import 'package:harcapp_core/song_book/published_songs/published_songs_store.dart';
import 'package:harcapp_core/song_book/repository/local_song_repository.dart';
import 'package:harcapp_core/song_book/repository/song_repository.dart';
import 'package:harcapp_core/song_book/similarity/similarity.dart';
import 'package:harcapp_core/song_book/song_reading.dart';

/// Co tyle strona oddaje wątek przy wczytywaniu śpiewnika — na webie
/// `compute` nie ma osobnego wątku, więc długie wczytywanie idzie kawałkami.
const Duration loadSlice = Duration(milliseconds: 12);

/// Piosenki z [pools] w [repository], w kolejności śpiewnika, każda
/// z mapy z pliku (jak w `.hrcpsng`) przez [songOf]. Zepsuta pojedyncza
/// piosenka wypada, reszta zostaje.
Future<List<T>> readPublishedSongs<T>(
    SongRepository repository,
    List<SongPool> pools,
    T Function(String id, Map map) songOf,
    {Duration slice = loadSlice}) async {
  final List<T> songs = [];
  final Stopwatch sw = Stopwatch()..start();
  for(final SongPool pool in pools){
    final Map<String, String> codes = await repository.allCodes(pool);
    // Płaska pętla z klamrami: DDC (web w trybie debug) kończy `for-in` bez
    // klamer z `await` w środku po pierwszym obrocie.
    for(final MapEntry(key: id, value: code) in codes.entries){
      final T? song = _songOf(id, code, songOf);
      if(song != null) songs.add(song);
      if(sw.elapsed >= slice){
        await Future<void>.delayed(Duration.zero);
        sw.reset();
      }
    }
  }
  return songs;
}

T? _songOf<T>(String id, String code, T Function(String id, Map map) songOf){
  try {
    return songOf(id, jsonDecode(code));
  } on Object catch(e, s){
    debugPrint('Pominięto piosenkę $id: $e\n$s');
    return null;
  }
}

Future<SongRepository>? _repository;

/// Śpiewnik apki dla całej strony: plik bazy z assetów `harcapp_core`
/// otwarty w pamięci przeglądarki. Otwierany raz, przy pierwszym użyciu,
/// i otwarty do końca — śpiewnik dla czytelników w nim szuka. Nieudane
/// otwarcie da się ponowić.
Future<SongRepository> publishedSongRepository() => _repository ??= () async {
  try {
    final SongRepository repository = LocalSongRepository(
      published: DriftPublishedSongsStore.bundled(),
    );
    await repository.open();
    return repository;
  } on Object {
    _repository = null;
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
    await publishedSongRepository(),
    const [SongPool.official, SongPool.hidden],
    publishedSongSimilarityEntry,
  );
  return SimilarityIndex.inSlices(entries, slice: loadSlice);
}

/// Piosenka śpiewnika z mapy (jak w `.hrcpsng`) jako wpis indeksu podobnych:
/// sam nagłówek i odcisk. Stare klucze zamienione jak przy każdym wejściu
/// piosenki z zewnątrz.
SimilarityEntry<SongHeader> publishedSongSimilarityEntry(String id, Map map){
  final (:header, :content) = parseSong(id, SongPool.ofId(id), upgradeLegacySongMap(map));
  return (song: header, profile: SongSimilarityProfile.of(header, content));
}

/// Pełna piosenka śpiewnika apki do podglądu porównania — z bazy, dopiero gdy
/// ktoś ją otworzy. `null`, gdy w bazie jej nie ma.
Future<SongReading?> publishedSongReading(SongHeader header) async {
  final SongContent? content = await (await publishedSongRepository()).content(header.id);
  return content == null? null: SongReading(header, content);
}
