import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:harcapp_core/song_book/published_songs/published_songs_store.dart';
import 'package:harcapp_core/song_book/repository/local_song_repository.dart';
import 'package:harcapp_core/song_book/repository/song_repository.dart';
import 'package:harcapp_core/song_book/song_pool.dart';
import 'package:harcapp_core/song_book/similarity/similarity.dart';
import 'package:harcapp_core/song_book/song_editor/song_raw.dart';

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

/// Cały śpiewnik apki (oficjalne i niejawne) jako indeks do porównań.
/// Indeks dochodzi w tle (do tego czasu `SimilarSongProvider.loaded` jest
/// `false`).
Future<SimilarityIndex<SongRaw>> loadPublishedSongsSimilarityIndex() async {
  final List<SongRaw> songs = await readPublishedSongs(
    await publishedSongRepository(),
    const [SongPool.official, SongPool.hidden],
    SongRaw.fromApiRespMap,
  );
  return SimilarityIndex.inSlices(songs, slice: loadSlice);
}
